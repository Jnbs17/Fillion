--!strict
--[[
	PlayerPrefs: small per-player settings that are remembered between visits.
	Right now just "music on/off".

	The value lives on the player as an attribute ("MusicOn") so the player's
	screen can read it straight away. It is loaded from a DataStore when the
	player joins and saved when they leave.

	In Studio, saving needs: Home -> Game Settings -> Security ->
	"Enable Studio Access to API Services". Without it the game still works;
	the setting just isn't remembered.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local PlayerPrefs = {}

local STORE_NAME = "FillionPrefs_v1"
local DEFAULTS = { musicOn = true }

type Prefs = { musicOn: boolean }

local store: DataStore? = nil
local okStore, result = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if okStore then
	store = result
end

local loaded: { [Player]: Prefs } = {}
local dirty: { [Player]: boolean } = {}

local function key(player: Player): string
	return "u" .. player.UserId
end

local function load(player: Player)
	local prefs: Prefs = { musicOn = DEFAULTS.musicOn }
	if store and player.UserId > 0 then
		for attempt = 1, 3 do
			local ok, data = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				if typeof(data) == "table" and typeof(data.musicOn) == "boolean" then
					prefs.musicOn = data.musicOn
				end
				break
			end
			task.wait(attempt)
		end
	end
	if player.Parent then
		loaded[player] = prefs
		player:SetAttribute("MusicOn", prefs.musicOn)
	end
end

local function save(player: Player)
	local prefs = loaded[player]
	if not (store and prefs and dirty[player]) or player.UserId <= 0 then
		return
	end
	local ok = pcall(function()
		(store :: DataStore):SetAsync(key(player), { musicOn = prefs.musicOn })
	end)
	if ok then
		dirty[player] = nil
	end
end

function PlayerPrefs.setMusic(player: Player, on: boolean)
	local prefs = loaded[player]
	if not prefs or prefs.musicOn == on then
		return
	end
	prefs.musicOn = on
	dirty[player] = true
	player:SetAttribute("MusicOn", on)
end

function PlayerPrefs.start(setMusicRemote: RemoteEvent, allow: (Player, string, number, number) -> boolean)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		loaded[player] = nil
		dirty[player] = nil
	end)
	game:BindToClose(function()
		for player in loaded do
			save(player)
		end
	end)
	setMusicRemote.OnServerEvent:Connect(function(player: Player, on: unknown)
		if typeof(on) ~= "boolean" or not allow(player, "prefs", 3, 1) then
			return
		end
		PlayerPrefs.setMusic(player, on)
	end)
end

return PlayerPrefs
