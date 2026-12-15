--!strict
--[[
	Match: one game in progress, solo or online.

	A round is Config.QUESTIONS_PER_ROUND questions. For each question players
	type as many right answers as they can before the timer ends; every right
	answer is worth Config.POINTS_PER_ANSWER. After the last question, whoever
	is top of the table wins the round and gets 1 win (ties all get one).

	Online: one shared match per server; rounds start once enough players
	have joined. Solo: a private match for one player; you chase your best score.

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
	sendFeed: (Player, Types.FeedItem) -> (),
	onRoundWin: (Player) -> (), -- online: add a win to the player's stats
	onSoloScore: (Player, number) -> number, -- solo: record a score, returns best
}

type Member = {
	player: Player,
	score: number,
	wins: number,
	used: { [number]: boolean }, -- players I named this question
	mine: { string }, -- their names, for my screen
	best: number,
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
	takenBy: { [number]: string },
	givenThisQuestion: { [number]: boolean },
	endsAt: number?,
	duration: number?,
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
		phase = "waiting" :: Types.Phase,
		round = 0,
		questionNumber = 0,
		question = nil,
		takenBy = {},
		givenThisQuestion = {},
		endsAt = nil,
		duration = nil,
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
		used = {},
		mine = {},
		best = 0,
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

-- The table, best first. Ties are broken by who joined first, so it doesn't jump around.
function Match._rows(self: Match): { TableRow }
	local list: { Member } = {}
	for _, m in self.members do
		table.insert(list, m)
	end
	table.sort(list, function(a: Member, b: Member): boolean
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.joinedAt < b.joinedAt
	end)
	local rows: { TableRow } = {}
	for _, m in list do
		table.insert(rows, {
			userId = m.player.UserId,
			name = m.player.DisplayName,
			score = m.score,
			wins = m.wins,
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
		prompt = if showQuestion and q then q.prompt else nil,
		answersPossible = if showQuestion and q then q.count else nil,
		endsAt = self.endsAt,
		duration = self.duration,
		needed = if self.phase == "waiting" then math.max(0, Config.MIN_PLAYERS_ONLINE - self:memberCount()) else nil,
		rows = rows,
		mine = if showQuestion then member.mine else nil,
		examples = if self.phase == "reveal" then self.examples else nil,
		winners = if self.phase == "roundEnd" then self.winners else nil,
		best = if self.kind == "solo" then member.best else nil,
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

-- Waits, but gives up early if the match was stopped. Returns false if stopped.
function Match._wait(self: Match, seconds: number): boolean
	local finish = os.clock() + seconds
	while self.alive and os.clock() < finish do
		task.wait(0.2)
	end
	return self.alive
end

local MESSAGES = {
	repeat_ = "You already named %s",
	taken = "%s was already taken",
	wrong = "%s doesn't fit this one",
	wrongNoName = "That player doesn't fit this one",
	unknown = "Not in our player list (check the spelling?)",
	ambiguous = "More than one player fits that name: add a first name",
}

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

	local taken = if self.kind == "online" and Config.SHARED_ANSWERS_ONLINE then self.takenBy else nil
	local verdict, id = AnswerMatcher.judge(self.index, typed, q.valid, member.used, taken)
	local name = if id then self.bank.players[id].name else nil

	if verdict == "correct" and id and name then
		member.used[id] = true
		table.insert(member.mine, name)
		self.givenThisQuestion[id] = true
		if taken then
			self.takenBy[id] = player.DisplayName
		end
		member.score += Config.POINTS_PER_ANSWER
		self.hooks.sendResult(player, {
			verdict = "correct",
			name = name,
			text = name .. "!",
			points = Config.POINTS_PER_ANSWER,
		})
		local feed = { who = player.DisplayName, userId = player.UserId, name = name }
		for other in self.members do
			self.hooks.sendFeed(other, feed)
		end
		self:broadcast()
		return
	end

	local text
	if verdict == "repeat" then
		text = string.format(MESSAGES.repeat_, name or "that player")
	elseif verdict == "taken" then
		local by = if id then self.takenBy[id] else nil
		text = string.format(MESSAGES.taken, name or "That player") .. (if by then " by " .. by else "")
	elseif verdict == "wrong" then
		text = if name then string.format(MESSAGES.wrong, name) else MESSAGES.wrongNoName
	elseif verdict == "ambiguous" then
		text = MESSAGES.ambiguous
	else
		text = MESSAGES.unknown
	end
	self.hooks.sendResult(player, { verdict = verdict, name = name, text = text })
end

function Match._playRound(self: Match): boolean
	self.round += 1
	self.winners = nil
	self.winnerIds = {}
	for _, m in self.members do
		m.score = 0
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
		self.takenBy = {}
		self.givenThisQuestion = {}
		for _, m in self.members do
			m.used = {}
			m.mine = {}
		end
		self:_setPhase("question", Config.QUESTION_SECONDS)
		if not self:_wait(Config.QUESTION_SECONDS) then
			return false
		end

		self.examples = QuestionBank.examples(self.bank, q, self.givenThisQuestion, Config.EXAMPLES_SHOWN, self.rng)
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
