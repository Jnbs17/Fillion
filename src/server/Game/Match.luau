--!strict
--[[
	Match: one game in progress, solo or online.

	A round is Config.QUESTIONS_PER_ROUND clues. Each player gets ONE answer
	per clue. The clue ends when the timer runs out, or as soon as every
	player has answered. Then:

	  1. trophy cabinet: everyone's answers are revealed. A right answer wins
	     a trophy; the more niche the answer, the bigger the trophy and the
	     points (Config.TIERS, see Rarity.luau for how niche is measured)
	  2. leaderboard: points so far this round

	After the last clue, whoever is top of the table wins the round and gets
	1 win (ties all get one).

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
local Rarity = require(script.Parent.Rarity)

type State = Types.State
type TableRow = Types.TableRow
type AnswerResult = Types.AnswerResult

export type Hooks = {
	sendState: (Player, State) -> (),
	sendResult: (Player, AnswerResult) -> (),
	onRoundWin: (Player) -> (), -- online: add a win to the player's stats
	onSoloScore: (Player, number) -> number, -- solo: record a score, returns best
	onTrophy: (Player, number) -> (), -- a right answer won a trophy of this tier (for their stadium)
}

type Member = {
	player: Player,
	score: number,
	gained: number,
	previousRank: number?,
	wins: number,
	answerId: number?, -- the player they locked in this question
	answeredAfter: number, -- seconds into the question when they answered
	suggested: { key: string, ids: { number } }?, -- autocorrect options waiting for Confirm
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
		gained = 0,
		previousRank = nil,
		wins = 0,
		answerId = nil,
		answeredAfter = 0,
		suggested = nil,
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
			gained = m.gained,
			previousRank = m.previousRank,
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

	-- Look the answer up in the whole list. A correctly spelt name locks in;
	-- a typo, or a surname several players share, needs a Confirm first.
	local kind, ids = AnswerMatcher.lookup(self.index, typed)
	if kind == "none" then
		self.hooks.sendResult(player, { verdict = "unknown", text = "Not in our player list. Check the spelling?" })
		return
	end
	if kind == "exact" and #ids == 1 and not Config.CONFIRM_EXACT then
		self:_lockIn(member, ids[1])
		return
	end

	-- Best guesses first: the better-known player, then A-Z.
	local players = self.bank.players
	table.sort(ids, function(a: number, b: number): boolean
		local fa, fb = players[a].fame or 3, players[b].fame or 3
		if fa ~= fb then
			return fa < fb
		end
		return players[a].name < players[b].name
	end)
	local options: { number } = {}
	local names: { string } = {}
	for i = 1, math.min(#ids, Config.MAX_SUGGESTIONS) do
		options[i] = ids[i]
		names[i] = players[ids[i]].name
	end
	member.suggested = { key = q.key, ids = options }
	local text = if kind == "exact"
		then (if #ids > #options then "Lots of players have that name. Pick one or add a first name:" else "Which one do you mean?")
		elseif #options == 1 then "Did you mean…"
		else "Did you mean one of these?"
	self.hooks.sendResult(player, { verdict = "suggest", text = text, options = names })
end

--[[
	The player pressed Confirm on a suggestion. `choice` is its number (1, 2, ...).
]]
function Match.confirm(self: Match, player: Player, choice: number)
	local member = self.members[player]
	local q = self.question
	if not member or self.phase ~= "question" or not q or member.answerId then
		return
	end
	local suggested = member.suggested
	-- the suggestion must be for this clue, and the choice one we offered
	if not suggested or suggested.key ~= q.key then
		return
	end
	local id = suggested.ids[choice]
	if not id then
		return
	end
	self:_lockIn(member, id)
end

function Match._lockIn(self: Match, member: Member, id: number)
	member.answerId = id
	member.suggested = nil
	member.answeredAfter = os.clock() - self.questionStarted
	local name = self.bank.players[id].name
	self.hooks.sendResult(member.player, { verdict = "locked", name = name, text = name })
	self:broadcast() -- everyone sees that this player has answered (not what)
end

-- Score the clue that just closed: each right answer gets a trophy tier.
function Match._scoreQuestion(self: Match, q: QuestionBank.Question)
	local players = self.bank.players
	local function fameOf(id: number): number
		return players[id].fame or 3
	end

	-- Remember places before this clue, for the leaderboard animation.
	for rank, m in sortedMembers(self.members) do
		m.previousRank = rank
		m.gained = 0
	end

	-- How many people gave each right answer
	local said: { [number]: number } = {}
	local correctCount = 0
	for _, m in self.members do
		if m.answerId and q.valid[m.answerId] then
			said[m.answerId] = (said[m.answerId] or 0) + 1
			correctCount += 1
		end
	end

	local tiers = Config.TIERS
	local online = self.kind == "online"
	local results: { Types.RevealRow } = {}
	local given: { [number]: boolean } = {}
	for _, m in sortedMembers(self.members) do
		local id = m.answerId
		local correct = id ~= nil and q.valid[id] == true
		local tier, points, unique, same = 0, 0, false, 0
		if id and correct then
			given[id] = true
			same = said[id] or 1
			unique = online and same == 1 and correctCount > 1
			local niche = Rarity.score(fameOf(id), Rarity.relative(fameOf, q.valid, id), same, correctCount, online)
			tier = Rarity.tier(niche, #tiers)
			points = tiers[tier].points
			m.score += points
			m.gained = points
			self.hooks.onTrophy(m.player, tier)
		end
		table.insert(results, {
			userId = m.player.UserId,
			name = m.player.DisplayName,
			answer = if id then players[id].name else nil,
			correct = correct,
			tier = tier,
			points = points,
			fame = if id then fameOf(id) else nil,
			sameCount = same,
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
		m.gained = 0
		m.previousRank = nil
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
		self:_setPhase("reveal", Config.CABINET_SECONDS)
		if not self:_wait(Config.CABINET_SECONDS) then
			return false
		end
		-- Leaderboard after every clue except the last (the full-time table follows that one)
		if i < #questions then
			self:_setPhase("standings", Config.STANDINGS_SECONDS)
			if not self:_wait(Config.STANDINGS_SECONDS) then
				return false
			end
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
