--!strict
--[[
	Profiles: saves and loads each player's progress safely.

	* Session lock: while you're in a server, your save is marked as "in use
	  by server X". Another server waits for the lock instead of loading
	  stale data, so joining a new server can't roll back your progress.
	* Every DataStore call retries with a growing pause (DataStores fail now
	  and then; that's normal).
	* Autosave every minute, save on leave, and save everyone when the server
	  shuts down (BindToClose).
	* Old saves are upgraded with `migrate` when the shape changes.
	* In Studio without "Enable Studio Access to API Services", progress is
	  kept in memory only and a warning is printed.

	Only the server uses this. Other scripts read and change `profile.data`
	and then call Profiles.touch(player).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Settings = require(game:GetService("ReplicatedStorage").Shared.Progression.Settings)
local Catalog = require(game:GetService("ReplicatedStorage").Shared.Progression.Catalog)

local Profiles = {}

local SCHEMA = 1
local LOCK_STALE = 30 * 60 -- a lock older than this is from a crashed server
local AUTOSAVE_SECONDS = 60
local LOAD_ATTEMPTS = 6 -- with waits of 1, 2, 4, 8, 15 seconds while locked
local RECEIPTS_KEPT = 100

export type Data = {
	schema: number,
	xp: number,
	coins: number,
	tokens: { hint: number, skip: number, rarest: number },
	playtime: { day: number, seconds: number, reached: number }, -- today's active play
	stats: { rounds: number, wins: number, correct: number, worldCups: number, soloBest: number },
	daily: {
		streak: number,
		best: number,
		lastDay: number, -- day number of the last Daily 7 finished
		startedDay: number, -- day number of the last Daily 7 started (one try a day)
		score: number, -- score of that Daily 7
		challengeDay: number,
		progress: { [string]: number }, -- challenge id -> progress
		claimed: { [string]: boolean },
		freeHintDay: number, -- VIP free hint
	},
	ranked: { rating: number, games: number, wins: number, peak: number, season: number },
	weekly: { week: number, points: number },
	event: { id: string, week: number, rounds: number },
	season: { number: number, xp: number, premium: boolean, claimedFree: { number }, claimedPremium: { number } },
	inventory: { [string]: boolean },
	equipped: { [string]: string },
	receipts: { { id: string, at: number } },
	-- tutorial, duels and friend invites (Social/Service.luau)
	social: {
		tutorialDone: boolean,
		referredBy: number, -- who invited you (0 = nobody)
		referralCounted: boolean, -- your inviter has been told you played a round
		friends: { [string]: boolean }, -- friends you invited who paid out (userId as text)
		rewardDay: number,
		rewardedToday: number,
		duels: number,
		duelWins: number,
	},
}

export type Profile = {
	player: Player,
	data: Data,
	dirty: boolean,
	released: boolean,
}

function Profiles.defaultData(): Data
	local inventory = {}
	for _, item in Catalog.items do
		if item.free then
			inventory[item.id] = true
		end
	end
	local equipped = {}
	for kind, id in Catalog.DEFAULTS do
		equipped[kind] = id
	end
	return {
		schema = SCHEMA,
		xp = 0,
		coins = 0,
		tokens = { hint = Settings.STARTING_TOKENS.hint, skip = Settings.STARTING_TOKENS.skip, rarest = Settings.STARTING_TOKENS.rarest },
		playtime = { day = -1, seconds = 0, reached = 0 },
		stats = { rounds = 0, wins = 0, correct = 0, worldCups = 0, soloBest = 0 },
		daily = { streak = 0, best = 0, lastDay = -1, startedDay = -1, score = 0, challengeDay = -1, progress = {}, claimed = {}, freeHintDay = -1 },
		ranked = { rating = Settings.RANKED.START_RATING, games = 0, wins = 0, peak = Settings.RANKED.START_RATING, season = 0 },
		weekly = { week = -1, points = 0 },
		event = { id = "", week = -1, rounds = 0 },
		season = { number = 0, xp = 0, premium = false, claimedFree = {}, claimedPremium = {} },
		inventory = inventory,
		equipped = equipped,
		receipts = {},
		social = {
			tutorialDone = false,
			referredBy = 0,
			referralCounted = false,
			friends = {},
			rewardDay = -1,
			rewardedToday = 0,
			duels = 0,
			duelWins = 0,
		},
	}
end

-- Fill in anything missing from an older save, and upgrade old shapes.
-- When you change Data, bump SCHEMA and add a step here.
local function migrate(saved: any): Data
	local fresh = Profiles.defaultData() :: any
	if typeof(saved) ~= "table" then
		return fresh
	end
	local function fill(into: any, defaults: any)
		for k, v in defaults do
			if into[k] == nil then
				into[k] = v
			elseif typeof(v) == "table" and typeof(into[k]) == "table" and next(v) ~= nil and #v == 0 then
				fill(into[k], v)
			end
		end
	end
	fill(saved, fresh)
	-- (future) if saved.schema < 2 then ... end
	saved.schema = SCHEMA
	-- free items added after the save was made
	for _, item in Catalog.items do
		if item.free then
			saved.inventory[item.id] = true
		end
	end
	return saved :: Data
end

-- DataStore plumbing -------------------------------------------------------------

local store: DataStore? = nil
local offline = false
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Settings.DATASTORE_NAME)
	end)
	if ok then
		store = result
	else
		offline = true
		warn("[Fillion] DataStores unavailable, progress will not be saved:", result)
	end
end

local function isStudioNoAccess(err: string): boolean
	return RunService:IsStudio() and (string.find(err, "403", 1, true) ~= nil or string.find(err, "API", 1, true) ~= nil)
end

-- Runs `fn` up to `attempts` times with growing pauses. Returns ok, result.
local function retry<T>(attempts: number, fn: () -> T): (boolean, T | string)
	local lastErr = ""
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = tostring(result)
		if isStudioNoAccess(lastErr) then
			return false, lastErr
		end
		if attempt < attempts then
			task.wait(math.min(2 ^ (attempt - 1), 15))
		end
	end
	return false, lastErr
end

local function keyFor(userId: number): string
	return "u_" .. userId
end

-- The stored record: { data = Data, lock = { job, at }? }
type Record = { data: any, lock: { job: string, at: number }? }

local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
-- (plain callbacks, not a BindableEvent: those would copy the profile table)
local loadedCallbacks: { (Player, Profile) -> () } = {}

-- Runs `fn(player, profile)` each time a profile finishes loading.
function Profiles.onLoaded(fn: (Player, Profile) -> ())
	table.insert(loadedCallbacks, fn)
end

function Profiles.isOffline(): boolean
	return offline
end

function Profiles.get(player: Player): Profile?
	local p = profiles[player]
	if p and not p.released then
		return p
	end
	return nil
end

-- Mark a profile as changed so the next autosave writes it.
function Profiles.touch(player: Player)
	local p = profiles[player]
	if p then
		p.dirty = true
	end
end

--[[
	Load with session lock. Returns the profile, or nil if it couldn't be
	loaded (the player is kicked with a friendly message in that case so they
	never play on a blank save that would overwrite their real one).
]]
local function load(player: Player): Profile?
	local key = keyFor(player.UserId)
	if offline or not store then
		return { player = player, data = Profiles.defaultData(), dirty = false, released = false }
	end
	local ds = store :: DataStore
	for attempt = 1, LOAD_ATTEMPTS do
		local lockedByOther = false
		local ok, result = retry(4, function()
			return ds:UpdateAsync(key, function(old: Record?): Record?
				local now = os.time()
				if old and old.lock and old.lock.job ~= game.JobId and now - old.lock.at < LOCK_STALE then
					lockedByOther = true
					return nil -- don't write
				end
				lockedByOther = false
				return { data = if old then old.data else nil, lock = { job = game.JobId, at = now } }
			end)
		end)
		if not ok then
			local err = tostring(result)
			if isStudioNoAccess(err) then
				offline = true
				warn("[Fillion] Studio has no DataStore access, so progress won't be saved this session. Turn on Game Settings > Security > Enable Studio Access to API Services to test saving.")
				return { player = player, data = Profiles.defaultData(), dirty = false, released = false }
			end
			warn(`[Fillion] couldn't load {player.Name}'s progress: {err}`)
			break
		end
		if not lockedByOther then
			local record = result :: Record
			return { player = player, data = migrate(record and record.data), dirty = false, released = false }
		end
		if not player.Parent then
			return nil
		end
		task.wait(math.min(2 ^ (attempt - 1), 15))
	end
	if player.Parent then
		player:Kick("Your progress is still saving from your last server. Please rejoin in a few seconds.")
	end
	return nil
end

--[[
	Save a profile. `release` also drops the session lock (on leave/shutdown).
	Returns true if it was written.
]]
local function save(profile: Profile, release: boolean): boolean
	if offline or not store then
		profile.dirty = false
		return true
	end
	local ds = store :: DataStore
	local key = keyFor(profile.player.UserId)
	-- keep the receipt list short
	local receipts = profile.data.receipts
	while #receipts > RECEIPTS_KEPT do
		table.remove(receipts, 1)
	end
	local stolen = false
	local ok, err = retry(4, function()
		return ds:UpdateAsync(key, function(old: Record?): Record?
			if old and old.lock and old.lock.job ~= game.JobId then
				stolen = true -- another server took over (we must have been frozen): don't overwrite
				return nil
			end
			stolen = false
			return {
				data = profile.data,
				lock = if release then nil else { job = game.JobId, at = os.time() },
			}
		end)
	end)
	if not ok then
		warn(`[Fillion] save failed for {profile.player.Name}: {err}`)
		return false
	end
	if stolen then
		warn(`[Fillion] {profile.player.Name}'s save is in use by another server; not overwriting`)
		profile.released = true
		if profile.player.Parent then
			profile.player:Kick("You joined from another server. Please rejoin.")
		end
		return false
	end
	profile.dirty = false
	return true
end

-- Save right now (for purchases). Returns true if written.
function Profiles.saveNow(player: Player): boolean
	local p = Profiles.get(player)
	if not p then
		return false
	end
	return save(p, false)
end

local function onPlayerAdded(player: Player)
	if profiles[player] or loading[player] then
		return
	end
	loading[player] = true
	local profile = load(player)
	loading[player] = nil
	if not profile then
		return
	end
	if not player.Parent then
		-- left while loading: let the lock go
		task.spawn(save, profile, true)
		return
	end
	profiles[player] = profile
	for _, fn in loadedCallbacks do
		task.spawn(fn, player, profile)
	end
end

local function onPlayerRemoving(player: Player)
	-- Deferred so other leave handlers (ranked penalties, leaderboards) can
	-- still change the profile before the final save.
	task.defer(function()
		local profile = profiles[player]
		if not profile or profile.released then
			profiles[player] = nil
			return
		end
		save(profile, true)
		profile.released = true
		profiles[player] = nil
	end)
end

function Profiles.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, profile in profiles do
				if profile.dirty and not profile.released then
					task.spawn(save, profile, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player, profile in profiles do
			if not profile.released then
				pending += 1
				task.spawn(function()
					save(profile, true)
					profile.released = true
					pending -= 1
				end)
			end
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Profiles
