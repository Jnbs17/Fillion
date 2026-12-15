--!strict
--[[
	Match: one game in progress, solo or online.

	A round is Config.QUESTIONS_PER_ROUND questions. Each player gets ONE
	answer per question. The question ends when the timer runs out, or as soon
	as every player has answered. Then everyone's answers are revealed:

	  right answer   Config.POINTS_CORRECT
	  + speed bonus  up to Config.SPEED_BONUS_MAX, less the longer you took
	  + unique bonus Config.UNIQUE_BONUS (online) if nobody else said the same player

	After the last question, whoever is top of the table wins the round and
	gets 1 win (ties all get one).

	Typing a name we don't know, or a surname that fits several players,
	doesn't use up your answer: you're asked to try again.

	All decisions happen here on the server. Screens only get told what to show.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AnswerMatcher = require(script.Parent.AnswerMatcher)
local QuestionBank = require(script.Parent.QuestionBank)

type State = Types.State
type TableRow = Types.TableRow
type AnswerResult = Types.AnswerResult

export type Hooks = {
	sendState: (Player, State) -> (),
	sendResult: (Player, AnswerResult) -> (),
	onRoundWin: (Player) -> (), -- online: add a win to the player's stats
	onSoloScore: (Player, number) -> number, -- solo: record a score, returns best
}

type Member = {
	player: Player,
	score: number,
	wins: number,
	answerId: number?, -- the player they locked in this question
	answeredAfter: number, -- seconds into the question when they answered
	best: number,
	newBest: boolean,
	joinedAt: number,
}

local Match = {}
Match.__index = Match

type MatchData = {
	kind: Types.Mode,
	bank: QuestionBank.Bank,
	index: AnswerMatcher.Index,
	hooks: Hooks,
	rng: Random,
	members: { [Player]: Member },
	alive: boolean,
	phase: Types.Phase,
	round: number,
	questionNumber: number,
	question: QuestionBank.Question?,
	questionStarted: number, -- os.clock() when the question opened
	endsAt: number?,
	duration: number?,
	results: { Types.RevealRow }?,
	examples: { string }?,
	winners: { string }?,
	winnerIds: { [number]: boolean },
	joinCounter: number,
}

export type Match = typeof(setmetatable({} :: MatchData, Match))

function Match.new(kind: Types.Mode, bank: QuestionBank.Bank, index: AnswerMatcher.Index, hooks: Hooks): Match
	local data: MatchData = {
		kind = kind,
		bank = bank,
		index = index,
		hooks = hooks,
		rng = Random.new(),
		members = {},
		alive = true,
		phase = "waiting",
		round = 0,
		questionNumber = 0,
		question = nil,
		questionStarted = 0,
		endsAt = nil,
		duration = nil,
		results = nil,
		examples = nil,
		winners = nil,
		winnerIds = {},
		joinCounter = 0,
	}
	local self = setmetatable(data, Match)
	task.spawn(function()
		self:_run()
	end)
	return self
end

function Match.memberCount(self: Match): number
	local n = 0
	for _ in self.members do
		n += 1
	end
	return n
end

function Match.add(self: Match, player: Player)
	if self.members[player] then
		return
	end
	self.joinCounter += 1
	self.members[player] = {
		player = player,
		score = 0,
		wins = 0,
		answerId = nil,
		answeredAfter = 0,
		best = 0,
		newBest = false,
		joinedAt = self.joinCounter,
	}
	self:broadcast()
end

function Match.remove(self: Match, player: Player)
	if not self.members[player] then
		return
	end
	self.members[player] = nil
	if self.kind == "solo" then
		self:stop()
	else
		self:broadcast()
	end
end

function Match.stop(self: Match)
	self.alive = false
end

local function sortedMembers(members: { [Player]: Member }): { Member }
	local list: { Member } = {}
	for _, m in members do
		table.insert(list, m)
	end
	table.sort(list, function(a: Member, b: Member): boolean
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.joinedAt < b.joinedAt
	end)
	return list
end

-- The table, best first. Ties keep join order so rows don't jump around.
function Match._rows(self: Match): { TableRow }
	local rows: { TableRow } = {}
	for _, m in sortedMembers(self.members) do
		table.insert(rows, {
			userId = m.player.UserId,
			name = m.player.DisplayName,
			score = m.score,
			wins = m.wins,
			answered = m.answerId ~= nil,
			isWinner = if self.phase == "roundEnd" and self.winnerIds[m.player.UserId] then true else nil,
		})
	end
	return rows
end

function Match._stateFor(self: Match, member: Member, rows: { TableRow }): State
	local q = self.question
	local showQuestion = self.phase == "question" or self.phase == "reveal"
	return {
		phase = self.phase,
		mode = self.kind,
		round = self.round,
		question = self.questionNumber,
		questionsPerRound = Config.QUESTIONS_PER_ROUND,
		category = if showQuestion and q then QuestionBank.categoryOf(q.kind) else nil,
		prompt = if showQuestion and q then q.prompt else nil,
		answersPossible = if showQuestion and q then q.count else nil,
		endsAt = self.endsAt,
		duration = self.duration,
		needed = if self.phase == "waiting" then math.max(0, Config.MIN_PLAYERS_ONLINE - self:memberCount()) else nil,
		rows = rows,
		myAnswer = if self.phase == "question" and member.answerId then self.bank.players[member.answerId].name else nil,
		results = if self.phase == "reveal" then self.results else nil,
		examples = if self.phase == "reveal" then self.examples else nil,
		winners = if self.phase == "roundEnd" then self.winners else nil,
		best = if self.kind == "solo" then member.best else nil,
		newBest = if self.kind == "solo" and self.phase == "roundEnd" then member.newBest else nil,
	}
end

function Match.broadcast(self: Match)
	local rows = self:_rows()
	for player, member in self.members do
		self.hooks.sendState(player, self:_stateFor(member, rows))
	end
end

function Match._setPhase(self: Match, phase: Types.Phase, seconds: number?)
	self.phase = phase
	self.endsAt = if seconds then Workspace:GetServerTimeNow() + seconds else nil
	self.duration = seconds
	self:broadcast()
end

-- Waits, but stops early if the match ends or `done()` says so. Returns false if the match ended.
function Match._wait(self: Match, seconds: number, done: (() -> boolean)?): boolean
	local finish = os.clock() + seconds
	while self.alive and os.clock() < finish do
		if done and done() then
			break
		end
		task.wait(0.1)
	end
	return self.alive
end

function Match._everyoneAnswered(self: Match): boolean
	local any = false
	for _, m in self.members do
		if m.answerId == nil then
			return false
		end
		any = true
	end
	return any
end

--[[
	A player typed an answer. Everything about it is decided here.
]]
function Match.submit(self: Match, player: Player, typed: string)
	local member = self.members[player]
	local q = self.question
	if not member then
		return
	end
	if self.phase ~= "question" or not q then
		self.hooks.sendResult(player, { verdict = "closed", text = "Wait for the next question" })
		return
	end
	if member.answerId then
		self.hooks.sendResult(player, { verdict = "already", text = "You've already locked in your answer" })
		return
	end

	local found, id = AnswerMatcher.identify(self.index, typed, q.valid)
	if found == "unknown" or not id then
		local text = if found == "ambiguous"
			then "More than one player has that name: add a first name"
			else "Not in our player list. Check the spelling?"
		self.hooks.sendResult(player, { verdict = found :: any, text = text })
		return
	end

	member.answerId = id
	member.answeredAfter = os.clock() - self.questionStarted
	local name = self.bank.players[id].name
	self.hooks.sendResult(player, { verdict = "locked", name = name, text = name })
	self:broadcast() -- everyone sees that this player has answered (not what)
end

-- Score the question that just closed and build the reveal list.
function Match._scoreQuestion(self: Match, q: QuestionBank.Question)
	-- How many people gave each right answer (for the unique bonus)
	local said: { [number]: number } = {}
	local correctCount = 0
	for _, m in self.members do
		if m.answerId and q.valid[m.answerId] then
			said[m.answerId] = (said[m.answerId] or 0) + 1
			correctCount += 1
		end
	end

	local results: { Types.RevealRow } = {}
	local given: { [number]: boolean } = {}
	for _, m in sortedMembers(self.members) do
		local id = m.answerId
		local correct = id ~= nil and q.valid[id] == true
		local points, speed, unique = 0, 0, false
		if id and correct then
			given[id] = true
			local timeLeft = math.clamp(1 - m.answeredAfter / Config.QUESTION_SECONDS, 0, 1)
			speed = math.floor(Config.SPEED_BONUS_MAX * timeLeft + 0.5)
			unique = self.kind == "online" and correctCount > 1 and said[id] == 1
			points = Config.POINTS_CORRECT + speed + (if unique then Config.UNIQUE_BONUS else 0)
			m.score += points
		end
		table.insert(results, {
			userId = m.player.UserId,
			name = m.player.DisplayName,
			answer = if id then self.bank.players[id].name else nil,
			correct = correct,
			points = points,
			speed = speed,
			unique = unique,
		})
	end
	self.results = results
	self.examples = QuestionBank.examples(self.bank, q, given, Config.EXAMPLES_SHOWN, self.rng)
end

function Match._playRound(self: Match): boolean
	self.round += 1
	self.winners = nil
	self.winnerIds = {}
	for _, m in self.members do
		m.score = 0
		m.newBest = false
		m.answerId = nil
	end

	self.questionNumber = 0
	self.question = nil
	self:_setPhase("countdown", Config.COUNTDOWN_SECONDS)
	if not self:_wait(Config.COUNTDOWN_SECONDS) then
		return false
	end

	local questions = QuestionBank.makeRound(self.bank, Config.QUESTIONS_PER_ROUND, self.rng)
	for i, q in questions do
		self.questionNumber = i
		self.question = q
		self.results = nil
		for _, m in self.members do
			m.answerId = nil
		end
		self.questionStarted = os.clock()
		self:_setPhase("question", Config.QUESTION_SECONDS)
		if not self:_wait(Config.QUESTION_SECONDS, function()
			return self:_everyoneAnswered()
		end) then
			return false
		end
		if self:_everyoneAnswered() and not self:_wait(Config.ALL_ANSWERED_PAUSE) then
			return false
		end

		self:_scoreQuestion(q)
		self:_setPhase("reveal", Config.REVEAL_SECONDS)
		if not self:_wait(Config.REVEAL_SECONDS) then
			return false
		end
		if self:memberCount() == 0 then
			-- everyone left: drop the rest of the round (online goes back to waiting)
			self.question = nil
			return self.alive
		end
	end
	self.question = nil
	for _, m in self.members do
		m.answerId = nil
	end

	-- Top of the table wins the round. Nobody wins with 0.
	local top = 0
	for _, m in self.members do
		top = math.max(top, m.score)
	end
	local winners: { string } = {}
	for player, m in self.members do
		if top > 0 and m.score == top then
			table.insert(winners, player.DisplayName)
			self.winnerIds[player.UserId] = true
			if self.kind == "online" then
				m.wins += 1
				self.hooks.onRoundWin(player)
			end
		end
		if self.kind == "solo" then
			m.newBest = m.score > m.best
			m.best = self.hooks.onSoloScore(player, m.score)
		end
	end
	table.sort(winners)
	self.winners = winners
	self:_setPhase("roundEnd", Config.ROUND_END_SECONDS)
	return self:_wait(Config.ROUND_END_SECONDS)
end

function Match._run(self: Match)
	while self.alive do
		if self.kind == "online" and self:memberCount() < Config.MIN_PLAYERS_ONLINE then
			if self.phase ~= "waiting" then
				self.question = nil
				self.questionNumber = 0
				self:_setPhase("waiting")
			end
			-- re-check every second; new players get the waiting screen from add()
			if not self:_wait(1) then
				break
			end
		elseif not self:_playRound() then
			break
		end
	end
end

return Match
