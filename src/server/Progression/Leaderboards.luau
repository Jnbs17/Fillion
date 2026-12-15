--!strict
--[[
	Leaderboards: global and friends tables.

	  weekly  points scored this week (resets Monday 00:00 UTC)
	  daily   today's Daily 7 score (resets 00:00 UTC)
	  ranked  ranked rating this season

	Each period gets its own OrderedDataStore ("Weekly_W2971"...), so a reset
	is just a new name: nothing has to be wiped.

	Scores are queued and written once a minute (and when a player leaves),
	so a busy server stays inside Roblox's DataStore limits. Global tops are
	cached for 90 seconds; friends' scores for 3 minutes.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")

local Shared = game:GetService("ReplicatedStorage").Shared
local Settings = require(Shared.Progression.Settings)
local Calendar = require(Shared.Progression.Calendar)
local PTypes = require(Shared.Progression.Types)

local Leaderboards = {}

export type BoardKind = "weekly" | "daily" | "ranked"

local TOP_CACHE = 90
local FRIEND_SCORE_CACHE = 180
local FRIEND_LIST_CACHE = 600
local FLUSH_SECONDS = 60

local enabled = true

function Leaderboards.disable()
	enabled = false
end

local function storeName(kind: BoardKind, now: number): string
	if kind == "weekly" then
		return "Weekly_W" .. Calendar.week(now)
	elseif kind == "daily" then
		return "Daily7_D" .. Calendar.day(now)
	end
	return "Ranked_S" .. Calendar.rankedSeason(now)
end

local stores: { [string]: OrderedDataStore } = {}
local function storeFor(name: string): OrderedDataStore?
	local existing = stores[name]
	if existing then
		return existing
	end
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(name)
	end)
	if ok then
		stores[name] = result
		return result
	end
	return nil
end

local function budget(kind: Enum.DataStoreRequestType): boolean
	local ok, left = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return ok and left > 2
end

-- Names ---------------------------------------------------------------------------
local names: { [number]: string } = {}
local function fillNames(ids: { number })
	local missing = {}
	for _, id in ids do
		if not names[id] then
			local p = Players:GetPlayerByUserId(id)
			if p then
				names[id] = p.DisplayName
			elseif id > 0 then
				table.insert(missing, id)
			end
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok then
		for _, info in infos do
			names[info.Id] = info.DisplayName
		end
	end
end

-- Writing ---------------------------------------------------------------------------
-- pending[storeName][userId] = value
local pending: { [string]: { [number]: number } } = {}

function Leaderboards.submit(player: Player, kind: BoardKind, value: number)
	if not enabled or player.UserId <= 0 then
		return
	end
	local name = storeName(kind, os.time())
	pending[name] = pending[name] or {}
	pending[name][player.UserId] = math.floor(value)
	names[player.UserId] = player.DisplayName
end

-- Put a score back in the queue after a failed write, unless a newer one arrived.
local function requeue(name: string, userId: number, value: number)
	local entries = pending[name]
	if not entries then
		entries = {}
		pending[name] = entries
	end
	if entries[userId] == nil then
		entries[userId] = value
	end
end

local function flush(onlyUserId: number?)
	-- Take the writes out of the queue first: the queue can change while we wait on Roblox.
	type Write = { name: string, userId: number, value: number }
	local writes: { Write } = {}
	for name, entries in pending do
		for userId, value in entries do
			if onlyUserId == nil or onlyUserId == userId then
				table.insert(writes, { name = name, userId = userId, value = value })
			end
		end
	end
	for _, w in writes do
		pending[w.name][w.userId] = nil
		if next(pending[w.name]) == nil then
			pending[w.name] = nil
		end
	end
	for _, w in writes do
		local store = storeFor(w.name)
		if store and budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
			local ok, err = pcall(function()
				(store :: OrderedDataStore):SetAsync(tostring(w.userId), w.value)
			end)
			if not ok then
				warn("[Fillion] leaderboard write failed:", err)
				requeue(w.name, w.userId, w.value) -- try again next time
			end
		else
			requeue(w.name, w.userId, w.value)
		end
	end
end

-- Reading ---------------------------------------------------------------------------
type Cached = { at: number, rows: { PTypes.BoardRow } }
local topCache: { [string]: Cached } = {}

function Leaderboards.top(kind: BoardKind): { PTypes.BoardRow }
	if not enabled then
		return {}
	end
	local name = storeName(kind, os.time())
	local cached = topCache[name]
	if cached and os.clock() - cached.at < TOP_CACHE then
		return cached.rows
	end
	local store = storeFor(name)
	if not store or not budget(Enum.DataStoreRequestType.GetSortedAsync) then
		return if cached then cached.rows else {}
	end
	local ok, page = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, Settings.LEADERBOARD_SIZE):GetCurrentPage()
	end)
	if not ok then
		warn("[Fillion] leaderboard read failed:", page)
		return if cached then cached.rows else {}
	end
	local ids = {}
	for _, entry in page do
		table.insert(ids, tonumber(entry.key) or 0)
	end
	fillNames(ids)
	local rows: { PTypes.BoardRow } = {}
	for i, entry in page do
		local id = tonumber(entry.key) or 0
		table.insert(rows, { rank = i, userId = id, name = names[id] or "Player", value = entry.value })
	end
	topCache[name] = { at = os.clock(), rows = rows }
	return rows
end

local friendLists: { [number]: { at: number, ids: { number } } } = {}
local function friendsOf(player: Player): { number }
	local cached = friendLists[player.UserId]
	if cached and os.clock() - cached.at < FRIEND_LIST_CACHE then
		return cached.ids
	end
	local ids: { number } = {}
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		while #ids < Settings.FRIENDS_LIMIT do
			for _, friend in pages:GetCurrentPage() do
				if #ids >= Settings.FRIENDS_LIMIT then
					break
				end
				table.insert(ids, friend.Id)
				names[friend.Id] = names[friend.Id] or friend.DisplayName
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if ok then
		friendLists[player.UserId] = { at = os.clock(), ids = ids }
	end
	return ids
end

local scoreCache: { [string]: { at: number, value: number? } } = {}
local function scoreOf(name: string, store: OrderedDataStore, userId: number): number?
	local key = name .. ":" .. userId
	local cached = scoreCache[key]
	if cached and os.clock() - cached.at < FRIEND_SCORE_CACHE then
		return cached.value
	end
	if not budget(Enum.DataStoreRequestType.GetAsync) then
		return if cached then cached.value else nil
	end
	local ok, value = pcall(function()
		return store:GetAsync(tostring(userId))
	end)
	if not ok then
		return if cached then cached.value else nil
	end
	local n = tonumber(value)
	scoreCache[key] = { at = os.clock(), value = n }
	return n
end

-- You and your friends, best first. `mine` is your own current value.
function Leaderboards.friends(player: Player, kind: BoardKind, mine: number?): { PTypes.BoardRow }
	if not enabled then
		return {}
	end
	local name = storeName(kind, os.time())
	local store = storeFor(name)
	local list: { PTypes.BoardRow } = {}
	if mine and mine > 0 then
		table.insert(list, { rank = 0, userId = player.UserId, name = player.DisplayName, value = mine })
	end
	if store then
		local ids = friendsOf(player)
		fillNames(ids)
		for _, id in ids do
			local value = scoreOf(name, store, id)
			if value and value > 0 then
				table.insert(list, { rank = 0, userId = id, name = names[id] or "Friend", value = value })
			end
		end
	end
	table.sort(list, function(a: PTypes.BoardRow, b: PTypes.BoardRow): boolean
		return a.value > b.value
	end)
	for i, row in list do
		row.rank = i
	end
	return list
end

function Leaderboards.start()
	task.spawn(function()
		while true do
			task.wait(FLUSH_SECONDS)
			if enabled then
				flush()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		friendLists[player.UserId] = nil
		if enabled then
			task.spawn(flush, player.UserId)
		end
	end)
	game:BindToClose(function()
		if enabled then
			flush()
		end
	end)
end

return Leaderboards
