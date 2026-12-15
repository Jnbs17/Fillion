--!strict
--[[
	StadiumService: each player's own stadium.

	* counts the trophies players win (Match tells us through a hook)
	* checks which stadiums a player owns (Game Passes, checked by Roblox)
	* handles "show this stadium", "change a colour", "buy" and "visit"
	* sends screens what they need to draw a stadium

	Nothing a screen sends is trusted: every request is type-checked,
	rate-limited and checked against what the player really owns.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stadiums = require(ReplicatedStorage.Shared.Stadiums)
local Net = require(script.Parent.Net)
local Profiles = require(script.Parent.Data.Profiles)
local ProfileSchema = require(ReplicatedStorage.Shared.ProfileSchema)

local StadiumService = {}

local IS_STUDIO = RunService:IsStudio()

-- Studio-only free unlocks for stadiums whose Game Pass isn't set up yet. Never saved.
local testUnlocks: { [Player]: { [string]: boolean } } = {}
-- Who is looking at whose stadium (so owners' changes reach visitors too).
local watching: { [Player]: Player } = {}

local function ownedSet(player: Player, data: ProfileSchema.Data): { [string]: boolean }
	local set = ProfileSchema.ownedSet(data)
	set[Stadiums.FREE] = true
	local tests = testUnlocks[player]
	if tests then
		for id in tests do
			set[id] = true
		end
	end
	return set
end

local function viewOf(owner: Player, data: ProfileSchema.Data, forMe: boolean): Stadiums.View
	local view: Stadiums.View = {
		ownerId = owner.UserId,
		ownerName = owner.DisplayName,
		isMine = forMe,
		stadium = data.stadium :: Stadiums.StadiumId,
		custom = table.clone(data.custom),
		trophies = table.clone(data.trophies),
	}
	if forMe then
		view.owned = ownedSet(owner, data)
		view.testUnlocks = if testUnlocks[owner] then table.clone(testUnlocks[owner]) else {}
		local others = {}
		for _, p in Players:GetPlayers() do
			if p ~= owner and Profiles.get(p) then
				table.insert(others, { userId = p.UserId, name = p.DisplayName })
			end
		end
		view.visitable = others
	end
	return view
end

local function notify(player: Player, text: string)
	Net.StadiumNotice:FireClient(player, text)
end

-- Send a player their own stadium, and refresh anyone visiting it.
local function push(player: Player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	if watching[player] == nil or watching[player] == player then
		Net.StadiumView:FireClient(player, viewOf(player, data, true))
	end
	for visitor, owner in watching do
		if owner == player and visitor ~= player then
			Net.StadiumView:FireClient(visitor, viewOf(player, data, false))
		end
	end
end

-- Keep the shown stadium and customisation within what the player owns.
local function enforceOwnership(player: Player, data: ProfileSchema.Data)
	local owned = ownedSet(player, data)
	if not owned[data.stadium] then
		data.stadium = Stadiums.FREE
	end
	data.custom = Stadiums.cleanCustom(data.custom, Stadiums.bestTier(owned))
end

local function grant(player: Player, id: string)
	local data = Profiles.get(player)
	if not data then
		return
	end
	if not table.find(data.owned, id) then
		table.insert(data.owned, id)
	end
end

local function ownsPass(player: Player, passId: number): boolean?
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return result
		end
		task.wait(attempt)
	end
	return nil -- couldn't tell
end

-- Called once a player's profile has loaded.
local function onLoaded(player: Player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	for _, s in Stadiums.LIST do
		if s.gamePassId > 0 and player.UserId > 0 then
			local owns = ownsPass(player, s.gamePassId)
			if owns then
				grant(player, s.id)
			end
		end
	end
	enforceOwnership(player, data)
	push(player)
	-- everyone else's visit list changes
	for _, other in Players:GetPlayers() do
		if other ~= player then
			push(other)
		end
	end
end

-- Match calls this for every trophy won.
function StadiumService.addTrophy(player: Player, tier: number)
	local data = Profiles.get(player)
	if not data or tier < 1 or tier > #data.trophies then
		return
	end
	data.trophies[tier] = math.min(data.trophies[tier] + 1, ProfileSchema.MAX_TROPHIES)
	push(player)
end

-- Requests from screens ------------------------------------------------------
local function select(player: Player, data: ProfileSchema.Data, id: unknown)
	if typeof(id) ~= "string" or not Stadiums.byId(id) then
		return
	end
	if not ownedSet(player, data)[id] then
		notify(player, "You don't own that stadium yet")
		return
	end
	data.stadium = id
	push(player)
end

local function customise(player: Player, data: ProfileSchema.Data, key: unknown, value: unknown)
	if typeof(key) ~= "string" or not Stadiums.isKey(key) then
		return
	end
	local best = Stadiums.bestTier(ownedSet(player, data))
	if not Stadiums.optionAllowed(key, value, best) then
		notify(player, "Unlock a bigger stadium to use that")
		return
	end
	(data.custom :: any)[key] = value
	push(player)
end

local function buy(player: Player, data: ProfileSchema.Data, id: unknown)
	local s = if typeof(id) == "string" then Stadiums.byId(id) else nil
	if not s or s.tier == 0 then
		return
	end
	if ownedSet(player, data)[s.id] then
		select(player, data, s.id)
		return
	end
	if s.gamePassId > 0 then
		MarketplaceService:PromptGamePassPurchase(player, s.gamePassId)
	elseif IS_STUDIO then
		local tests = testUnlocks[player] or {}
		testUnlocks[player] = tests
		tests[s.id] = true
		data.stadium = s.id
		notify(player, `Studio test unlock: {s.name}. This isn't saved.`)
		push(player)
	else
		notify(player, `{s.name} is coming soon`)
	end
end

--[[
	Show `visitor` the stadium of the player with `ownerUserId` (they must be
	in this server). Also for other systems, e.g. a Visit button on a
	leaderboard: pass openScreen = true to open the stadium screen for them.
]]
function StadiumService.visit(visitor: Player, ownerUserId: number, openScreen: boolean?): (boolean, string?)
	local target = Players:GetPlayerByUserId(ownerUserId)
	local data = target and Profiles.get(target)
	if not target or not data then
		return false, "That player isn't in this server"
	end
	watching[visitor] = target
	local view = viewOf(target, data, target == visitor)
	view.open = openScreen
	Net.StadiumView:FireClient(visitor, view)
	return true, nil
end

-- Does this player (in this server) have a stadium ready to show?
function StadiumService.hasStadium(userId: number): boolean
	local player = Players:GetPlayerByUserId(userId)
	return player ~= nil and Profiles.get(player) ~= nil
end

local function visit(player: Player, userId: unknown)
	if typeof(userId) ~= "number" then
		return
	end
	local ok, why = StadiumService.visit(player, userId, false)
	if not ok then
		notify(player, why or "Can't visit right now")
	end
end

local function home(player: Player)
	watching[player] = nil
	push(player)
end

Net.StadiumRequest.OnServerEvent:Connect(function(player: Player, action: unknown, a: unknown, b: unknown)
	if typeof(action) ~= "string" or not Net.allow(player, "stadium", 8, 4) then
		return
	end
	local data = Profiles.get(player)
	if not data then
		return
	end
	if action == "select" then
		select(player, data, a)
	elseif action == "custom" then
		customise(player, data, a, b)
	elseif action == "buy" then
		buy(player, data, a)
	elseif action == "visit" then
		visit(player, a)
	elseif action == "home" then
		home(player)
	end
end)

-- Robux purchases: Roblox tells the server when a Game Pass is bought.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	for _, s in Stadiums.LIST do
		if s.gamePassId > 0 and s.gamePassId == passId then
			local data = Profiles.get(player)
			grant(player, s.id)
			if data then
				data.stadium = s.id
				notify(player, `Welcome to {s.name}!`)
				push(player)
			end
		end
	end
end)

Profiles.loaded:Connect(onLoaded)
-- Profiles that finished loading before this module was ready
for _, player in Players:GetPlayers() do
	if Profiles.get(player) then
		task.spawn(onLoaded, player)
	end
end

Players.PlayerRemoving:Connect(function(player)
	testUnlocks[player] = nil
	watching[player] = nil
	for visitor, owner in watching do
		if owner == player then
			watching[visitor] = nil
			task.defer(push, visitor) -- send them home
		end
	end
	task.defer(function()
		for _, other in Players:GetPlayers() do
			push(other) -- refresh visit lists
		end
	end)
end)

return StadiumService
