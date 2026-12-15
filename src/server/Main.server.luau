--!strict
--[[
	Fillion server start-up.

	* loads the player list and builds the answer lookup
	* creates the RemoteEvents (Net)
	* keeps track of which match each player is in
	* checks every message a player sends before acting on it
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Net = require(script.Parent.Net)
local World = require(script.Parent.World)
local PlayerData = require(script.Parent.Data.Players)
local AnswerMatcher = require(script.Parent.Game.AnswerMatcher)
local QuestionBank = require(script.Parent.Game.QuestionBank)
local Match = require(script.Parent.Game.Match)
local Progression = require(script.Parent.Progression.Service)
local Calendar = require(ReplicatedStorage.Shared.Progression.Calendar)
local StadiumService = require(script.Parent.StadiumService)
local PlayerPrefs = require(script.Parent.PlayerPrefs)
local Social = require(script.Parent.Social.Service)

World.build()
PlayerPrefs.start(Net.SetMusic, Net.allow) -- remembers music on/off

-- Player list -> lookups (once, at start-up) ---------------------------------
local entries = {}
for id, p in PlayerData.players do
	table.insert(entries, { id = id, name = p.name, aliases = p.aliases })
end
local index = AnswerMatcher.buildIndex(entries)
local bank = QuestionBank.build(PlayerData.players)
print(`[Fillion] {#PlayerData.players} players loaded (list version {PlayerData.version})`)

-- Session stats shown in the Roblox player list -------------------------------
local function stat(player: Player, name: string): IntValue?
	local folder = player:FindFirstChild("leaderstats")
	local value = folder and folder:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value else nil
end

local function setupStats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = folder
	local best = Instance.new("IntValue")
	best.Name = "Solo Best"
	best.Parent = folder
	folder.Parent = player
end

-- Matches --------------------------------------------------------------------
local onlineMatch: Match.Match? = nil
local rankedMatch: Match.Match? = nil
local matchOf: { [Player]: Match.Match } = {}

local function lobbyState(): Types.State
	return {
		phase = "lobby",
		round = 0,
		question = 0,
		questionsPerRound = Config.QUESTIONS_PER_ROUND,
		rows = {},
	}
end

local hooks: Match.Hooks = {
	sendState = function(player, state)
		Net.State:FireClient(player, state)
	end,
	sendResult = function(player, result)
		Net.AnswerResult:FireClient(player, result)
	end,
	onRoundWin = function(player)
		local wins = stat(player, "Wins")
		if wins then
			wins.Value += 1
		end
	end,
	onSoloScore = function(player, score)
		local best = stat(player, "Solo Best")
		if best then
			best.Value = math.max(best.Value, score)
			return best.Value
		end
		return score
	end,
	-- progression: XP, streaks, ranked, events, looks (Progression/Service.luau)
	onRoundStart = Progression.hooks.onRoundStart,
	onRoundEnd = function(kind, results)
		Progression.hooks.onRoundEnd(kind, results)
		Social.onRoundEnd(kind, results) -- duel record, invite rewards
	end,
	onForfeit = Social.onForfeit,
	onLeave = Progression.hooks.onLeave,
	boosts = Progression.hooks.boosts,
	look = Progression.hooks.look,
	-- the Daily 7 and duels are one round: send everyone back to the lobby after it
	onFinished = function(_kind, players)
		for _, player in players do
			matchOf[player] = nil
			Net.State:FireClient(player, lobbyState())
		end
		Social.pushAll()
	end,
	onTrophy = function(player, tier)
		StadiumService.addTrophy(player, tier)
	end,
}

Progression.start({
	matchOf = function(player)
		return matchOf[player]
	end,
})

-- Personal stadiums plug into progression (Visit buttons on the leaderboards)
local StadiumBridge = require(script.Parent.Progression.StadiumBridge)
StadiumBridge.register({ visit = StadiumService.visit, hasStadium = StadiumService.hasStadium })

local function leave(player: Player)
	local current = matchOf[player]
	if current then
		matchOf[player] = nil
		current:remove(player)
		Social.pushAll() -- friends see you're free
	end
end

-- Parties and duels (Social/Service.luau) start and join matches through these.
local function startMatch(kind: Types.Mode, players: { Player }, options: Match.Options?): Match.Match
	local m = Match.new(kind, bank, index, hooks, options)
	for _, player in players do
		leave(player)
		matchOf[player] = m
		m:add(player)
	end
	return m
end

local function joinMatch(player: Player, m: Match.Match)
	if matchOf[player] == m then
		return
	end
	leave(player)
	matchOf[player] = m
	m:add(player)
end

Social.start({
	matchOf = function(player)
		return matchOf[player]
	end,
	toLobby = function(player)
		leave(player)
		if player.Parent then
			Net.State:FireClient(player, lobbyState())
		end
	end,
	startMatch = startMatch,
	joinMatch = joinMatch,
})

local function joinOnline(player: Player)
	leave(player)
	local m: Match.Match = onlineMatch or Match.new("online", bank, index, hooks)
	onlineMatch = m
	matchOf[player] = m
	m:add(player)
end

local function joinSolo(player: Player)
	leave(player)
	local m = Match.new("solo", bank, index, hooks)
	matchOf[player] = m
	m:add(player)
end

local function joinRanked(player: Player)
	local ok, reason = Progression.canJoin(player, "ranked")
	if not ok then
		Progression.notify(player, { kind = "error", title = reason or "Ranked isn't open yet" })
		return
	end
	leave(player)
	local m: Match.Match = rankedMatch or Match.new("ranked", bank, index, hooks)
	rankedMatch = m
	matchOf[player] = m
	m:add(player)
end

-- The Daily 7: today's seven clues, the same for everyone, once a day.
local function joinDaily(player: Player)
	local ok, reason = Progression.canJoin(player, "daily")
	if not ok then
		Progression.notify(player, { kind = "error", title = reason or "Daily 7 isn't available" })
		return
	end
	leave(player)
	local m = Match.new("daily", bank, index, hooks, { seed = Calendar.dailySeed(os.time()), oneRound = true })
	matchOf[player] = m
	m:add(player)
end

-- Messages from players: never trust them -------------------------------------
local ACTIONS: { [string]: (Player) -> () } = {
	solo = joinSolo,
	online = joinOnline,
	ranked = joinRanked,
	daily = joinDaily,
	leave = function(player)
		leave(player)
		Net.State:FireClient(player, lobbyState())
	end,
}

Net.Request.OnServerEvent:Connect(function(player: Player, action: unknown)
	if typeof(action) ~= "string" then
		return
	end
	local handler = ACTIONS[action]
	if not handler or not Net.allow(player, "request", 3, 1) then
		return
	end
	Progression.active(player)
	handler(player)
end)

Net.Submit.OnServerEvent:Connect(function(player: Player, text: unknown)
	if typeof(text) ~= "string" or #text == 0 or #text > Config.MAX_ANSWER_LENGTH * 4 then
		return
	end
	local m = matchOf[player]
	if not m then
		return
	end
	if not Net.allow(player, "submit", 6, 3) then
		Net.AnswerResult:FireClient(player, { verdict = "slow", text = "Slow down a little!" })
		return
	end
	if (utf8.len(text) or math.huge) > Config.MAX_ANSWER_LENGTH then
		return
	end
	Progression.active(player)
	m:submit(player, text)
end)

-- Confirm an autocorrect suggestion: `choice` must be a small whole number.
Net.Confirm.OnServerEvent:Connect(function(player: Player, choice: unknown)
	if typeof(choice) ~= "number" or choice ~= math.floor(choice) or choice < 1 or choice > Config.MAX_SUGGESTIONS then
		return
	end
	local m = matchOf[player]
	if not m or not Net.allow(player, "confirm", 4, 2) then
		return
	end
	m:confirm(player, choice)
end)

Players.PlayerAdded:Connect(function(player)
	setupStats(player)
	Net.State:FireClient(player, lobbyState())
end)
for _, player in Players:GetPlayers() do
	setupStats(player)
end

Players.PlayerRemoving:Connect(leave)
