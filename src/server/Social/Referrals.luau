--!strict
--[[
	Referrals: invite rewards waiting for an inviter who's in another server
	(or offline).

	When an invited friend plays their first round, their server adds the
	friend's id to the inviter's "pending" list in a DataStore. The inviter's
	server collects that list when they join, and every couple of minutes
	while they play, and pays out (Social/Service.luau checks every rule).

	In Studio without API access the list is kept in memory, so invites
	inside one test server still work.
]]

local DataStoreService = game:GetService("DataStoreService")

local SocialSettings = require(game:GetService("ReplicatedStorage").Shared.Social.Settings)

local Referrals = {}

local MAX_PENDING = 50 -- per inviter; more than this waiting is surely spam

type Record = { pending: { number } }

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(SocialSettings.INVITES.DATASTORE_NAME)
end)
local memory: { [number]: { number } } = {}
local useMemory = false

local function keyFor(inviterId: number): string
	return `inviter_{inviterId}`
end

-- Runs fn up to 3 times, with short pauses. Returns ok, result.
local function retry<T>(fn: () -> T): (boolean, T?)
	for attempt = 1, 3 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		local err = tostring(result)
		if string.find(err, "403", 1, true) or string.find(err, "API", 1, true) then
			useMemory = true -- Studio without API access
			return false, nil
		end
		task.wait(attempt * 2)
	end
	return false, nil
end

-- Tell `inviterId` (wherever they are) that `friendId` joined from their invite.
function Referrals.queue(inviterId: number, friendId: number)
	local ds = store
	if ds and not useMemory then
		local ok = retry(function()
			return ds:UpdateAsync(keyFor(inviterId), function(old: Record?): Record?
				local record: Record = if typeof(old) == "table" and typeof(old.pending) == "table" then old else { pending = {} }
				if table.find(record.pending, friendId) or #record.pending >= MAX_PENDING then
					return nil -- nothing to change
				end
				table.insert(record.pending, friendId)
				return record
			end)
		end)
		if ok or not useMemory then
			return
		end
	end
	local list = memory[inviterId] or {}
	memory[inviterId] = list
	if not table.find(list, friendId) and #list < MAX_PENDING then
		table.insert(list, friendId)
	end
end

-- Take every friend waiting for `inviterId` (the list is emptied).
function Referrals.collect(inviterId: number): { number }
	local taken: { number } = {}
	local ds = store
	if ds and not useMemory then
		retry(function()
			return ds:UpdateAsync(keyFor(inviterId), function(old: Record?): Record?
				taken = {} -- (Roblox may run this more than once)
				if typeof(old) ~= "table" or typeof(old.pending) ~= "table" or #old.pending == 0 then
					return nil
				end
				for _, id in old.pending do
					if typeof(id) == "number" then
						table.insert(taken, id)
					end
				end
				return { pending = {} }
			end)
		end)
	end
	local list = memory[inviterId]
	if list then
		memory[inviterId] = nil
		for _, id in list do
			table.insert(taken, id)
		end
	end
	return taken
end

return Referrals
