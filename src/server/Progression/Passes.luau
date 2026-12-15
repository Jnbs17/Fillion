--!strict
--[[
	Passes: which game passes each player owns.

	Checked once when they join (with retries), and updated the moment they
	buy one in-game. Only the server decides; a player's screen is just told.
	Passes with id 0 (not set up yet) are never owned.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Settings = require(game:GetService("ReplicatedStorage").Shared.Progression.Settings)

local Passes = {}

local owned: { [Player]: { [string]: boolean } } = {}
local changed = Instance.new("BindableEvent")
Passes.changed = changed.Event -- (player, passKey)

local function check(player: Player, passId: number): boolean
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok then
			return result == true
		end
		task.wait(attempt)
	end
	return false
end

function Passes.has(player: Player, key: string): boolean
	local mine = owned[player]
	return mine ~= nil and mine[key] == true
end

function Passes.all(player: Player): { [string]: boolean }
	local out = {}
	for key in Settings.PASSES do
		out[key] = Passes.has(player, key)
	end
	return out
end

local function keyForId(passId: number): string?
	if passId == 0 then
		return nil
	end
	for key, pass in Settings.PASSES do
		if pass.id == passId then
			return key
		end
	end
	return nil
end

local function onPlayerAdded(player: Player)
	local mine: { [string]: boolean } = {}
	owned[player] = mine
	for key, pass in Settings.PASSES do
		if pass.id ~= 0 then
			task.spawn(function()
				if check(player, pass.id) and owned[player] == mine then
					mine[key] = true
					changed:Fire(player, key)
				end
			end)
		end
	end
end

function Passes.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		if not purchased then
			return
		end
		local key = keyForId(passId)
		local mine = owned[player]
		-- Double-check with Roblox rather than trusting the event alone.
		if key and mine and check(player, passId) then
			mine[key] = true
			changed:Fire(player, key)
		end
	end)
end

return Passes
