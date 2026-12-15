--!strict
--[[
	Profiles: loads and saves each player's stadium and trophies.

	Safe-saving rules this follows:
	  * every DataStore call is retried with backoff
	  * reads and writes go through UpdateAsync only (no Get + Set races)
	  * session lock: one server owns a player's save at a time, so joining a
	    new server before the old one finished saving can't lose or copy data
	  * saves on a timer (staggered), when a player leaves, and when the
	    server shuts down
	  * if a save can't be loaded in the live game, the player is asked to
	    rejoin rather than playing on a blank profile that would overwrite it

	Gameplay never touches the DataStore: it changes the in-memory profile
	from Profiles.get(), and this module saves it.

	In Studio: turn on Game Settings > Security > "Enable Studio Access to
	API Services" to test saving. Without it you play on a fresh profile
	that isn't saved (the Output says so).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ProfileSchema = require(game:GetService("ReplicatedStorage").Shared.ProfileSchema)

export type Data = ProfileSchema.Data

local Profiles = {}

local STORE_NAME = "FillionProfiles"
local AUTOSAVE_SECONDS = 60
local LOCK_STALE_SECONDS = AUTOSAVE_SECONDS * 3 -- a crashed server's lock expires after this
local LOAD_ATTEMPTS = 5
local IS_STUDIO = RunService:IsStudio()
local JOB = if game.JobId ~= "" then game.JobId else "studio"

type Entry = {
	data: Data,
	saved: boolean, -- false = session-only (Studio without API access)
	saving: boolean,
}

local entries: { [Player]: Entry } = {}
local loadedEvent = Instance.new("BindableEvent")
Profiles.loaded = loadedEvent.Event -- (player) fired once a profile is ready

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn(`[Fillion] DataStore unavailable ({result}). Profiles won't be saved this session.`)
	end
end

local function retry<T>(attempts: number, fn: () -> T): (boolean, T | string)
	local delay = 1
	local lastError: any = nil
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		warn(`[Fillion] DataStore attempt {attempt}/{attempts} failed: {result}`)
		if attempt < attempts then
			task.wait(delay)
			delay = math.min(delay * 2, 16)
		end
	end
	return false, tostring(lastError)
end

local function keyOf(userId: number): string
	return `player_{userId}`
end

type Record = { data: any, lock: { job: string, at: number }? }

-- Claim the lock and read the save. Returns ("ok", data), ("locked", nil) or ("failed", reason).
local function claim(userId: number): (string, Data?, string?)
	local s = store
	if not s then
		return "failed", nil, "no DataStore"
	end
	local outcome = "failed"
	local loaded: Data? = nil
	local ok, err = retry(3, function()
		return s:UpdateAsync(keyOf(userId), function(old: any): any
			-- Never yield in here: work out the new value from the old one and return it.
			outcome = "failed"
			loaded = nil
			local record: Record = if typeof(old) == "table" then old else { data = nil, lock = nil }
			local lock = record.lock
			if lock and lock.job ~= JOB and os.time() - (lock.at or 0) < LOCK_STALE_SECONDS then
				outcome = "locked"
				return nil -- someone else's server is still saving: don't touch it
			end
			local data = ProfileSchema.clean(record.data)
			if not data then
				outcome = "newer"
				return nil -- saved by a newer version of the game: don't overwrite
			end
			outcome = "ok"
			loaded = data
			return { data = ProfileSchema.serialise(data), lock = { job = JOB, at = os.time() } }
		end)
	end)
	if not ok then
		return "failed", nil, tostring(err)
	end
	return outcome, loaded, nil
end

--[[
	Write the profile. `release` also clears the lock (player left or server
	closing). Won't write over a save that another server has since claimed.
]]
local function write(player: Player, entry: Entry, release: boolean): boolean
	local s = store
	if not entry.saved or not s then
		return true
	end
	local snapshot = ProfileSchema.serialise(entry.data)
	local ok = retry(if release then 5 else 2, function()
		return s:UpdateAsync(keyOf(player.UserId), function(old: any): any
			local record: Record? = if typeof(old) == "table" then old else nil
			local lock = record and record.lock
			if lock and lock.job ~= JOB then
				return nil -- another server owns this save now
			end
			return { data = snapshot, lock = if release then nil else { job = JOB, at = os.time() } }
		end)
	end)
	return ok
end

local function load(player: Player)
	local userId = player.UserId
	local data: Data? = nil
	local saved = true
	if not store or (IS_STUDIO and userId <= 0) then
		-- Studio without API access, or a Studio test player (negative id)
		data = ProfileSchema.new()
		saved = false
	else
		for attempt = 1, LOAD_ATTEMPTS do
			local outcome, result, reason = claim(userId)
			if outcome == "ok" then
				data = result
				break
			elseif outcome == "newer" then
				break
			elseif outcome == "failed" and IS_STUDIO then
				warn(`[Fillion] Couldn't load your profile in Studio ({reason}). Playing on a fresh profile that won't be saved.`)
				data = ProfileSchema.new()
				saved = false
				break
			end
			if not player.Parent then
				return
			end
			task.wait(if outcome == "locked" then 3 else 2) -- the old server may still be saving
		end
	end

	if not data then
		player:Kick("We couldn't load your trophies just now. Please rejoin in a moment: nothing has been lost.")
		return
	end
	local entry: Entry = { data = data, saved = saved, saving = false }
	if not player.Parent then
		-- left while loading: hand the lock straight back
		write(player, entry, true)
		return
	end
	entries[player] = entry
	loadedEvent:Fire(player)
end

function Profiles.get(player: Player): Data?
	local e = entries[player]
	return e and e.data
end

function Profiles.isSaved(player: Player): boolean
	local e = entries[player]
	return e ~= nil and e.saved
end

-- Autosave, spread out so everyone doesn't save on the same tick.
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		local list = {}
		for player in entries do
			table.insert(list, player)
		end
		local gap = if #list > 0 then AUTOSAVE_SECONDS * 0.8 / #list else 0
		for _, player in list do
			local e = entries[player]
			if e and not e.saving then
				e.saving = true
				task.spawn(function()
					write(player, e, false)
					e.saving = false
				end)
			end
			task.wait(gap)
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	load(player)
end)
for _, player in Players:GetPlayers() do
	task.defer(load, player) -- after the modules that listen to `loaded` are set up
end

Players.PlayerRemoving:Connect(function(player)
	local e = entries[player]
	if not e then
		return
	end
	entries[player] = nil -- stops autosave picking it up again
	while e.saving do -- let an autosave already under way finish first
		task.wait(0.1)
	end
	e.saving = true
	write(player, e, true)
end)

game:BindToClose(function()
	local pending = 0
	for player, e in entries do
		pending += 1
		entries[player] = nil
		task.spawn(function()
			while e.saving do
				task.wait(0.1)
			end
			e.saving = true
			write(player, e, true)
			pending -= 1
		end)
	end
	if IS_STUDIO then
		return
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.2)
	end
end)

return Profiles
