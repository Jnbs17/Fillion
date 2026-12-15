--!strict
--[[
	ProfileSchema: what we save for each player, and how to turn whatever is
	in the DataStore (old versions, missing fields, junk) into a clean
	profile. Pure logic with no Roblox APIs, so the tests can check it.
	(It sits in Shared next to the stadium list; only the server uses it.)

	Add a field: give it a default in `new`, clean it in `clean`, and if old
	saves need converting, bump VERSION and add a step to MIGRATIONS.
]]

-- `script` only exists in Roblox; the command-line tests load the file by path.
local Stadiums = if script then require(script.Parent.Stadiums) else require("./Stadiums")

type Custom = { seats: number, accent: number, pitch: number, lights: number } -- same as Stadiums.Custom

export type Data = {
	version: number,
	trophies: { number }, -- count per trophy tier, Config.TIERS order
	stadium: string, -- the stadium on show
	custom: Custom,
	owned: { string }, -- stadiums bought with Robux (checked against Game Passes too)
}

local ProfileSchema = {}

ProfileSchema.VERSION = 1
ProfileSchema.TIER_COUNT = 7 -- must match #Config.TIERS
ProfileSchema.MAX_TROPHIES = 1e9 -- sanity cap per tier

function ProfileSchema.new(): Data
	local trophies = table.create(ProfileSchema.TIER_COUNT, 0)
	return {
		version = ProfileSchema.VERSION,
		trophies = trophies,
		stadium = Stadiums.FREE,
		custom = Stadiums.cleanCustom(nil, 0),
		owned = {},
	}
end

-- version N -> N + 1. None yet: version 1 is the first.
local MIGRATIONS: { [number]: (any) -> any } = {}

local function count(v: unknown): number
	if typeof(v) ~= "number" or v ~= v then -- v ~= v catches NaN
		return 0
	end
	return math.clamp(math.floor(v :: number), 0, ProfileSchema.MAX_TROPHIES)
end

function ProfileSchema.ownedSet(data: Data): { [string]: boolean }
	local set = {}
	for _, id in data.owned do
		set[id] = true
	end
	return set
end

--[[
	Anything -> a valid profile. Returns nil if the save is from a NEWER
	version of the game than this server knows (it must not overwrite it).
]]
function ProfileSchema.clean(raw: unknown): Data?
	if typeof(raw) ~= "table" then
		return ProfileSchema.new()
	end
	local t = raw :: any
	local version = if typeof(t.version) == "number" then t.version else 1
	if version > ProfileSchema.VERSION then
		return nil
	end
	while version < ProfileSchema.VERSION do
		local step = MIGRATIONS[version]
		if not step then
			error(`no migration from profile version {version}`)
		end
		t = step(t)
		version += 1
	end

	local data = ProfileSchema.new()
	if typeof(t.trophies) == "table" then
		for i = 1, ProfileSchema.TIER_COUNT do
			data.trophies[i] = count(t.trophies[i])
		end
	end
	if typeof(t.owned) == "table" then
		local seen: { [string]: boolean } = {}
		for _, id in t.owned do
			local s = if typeof(id) == "string" then Stadiums.byId(id) else nil
			if s and s.tier > 0 and not seen[s.id] then
				seen[s.id] = true
				table.insert(data.owned, s.id)
			end
		end
	end
	if typeof(t.stadium) == "string" and Stadiums.byId(t.stadium) then
		data.stadium = t.stadium
	end
	-- Customisation is re-checked against what is owned once Game Passes are checked.
	data.custom = Stadiums.cleanCustom(t.custom, 3)
	return data
end

-- A plain copy to hand to UpdateAsync (no shared tables with the live profile).
function ProfileSchema.serialise(data: Data): any
	return {
		version = ProfileSchema.VERSION,
		trophies = table.clone(data.trophies),
		stadium = data.stadium,
		custom = table.clone(data.custom),
		owned = table.clone(data.owned),
	}
end

return ProfileSchema
