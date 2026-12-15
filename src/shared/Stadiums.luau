--!strict
--[[
	Stadiums: every player has their own stadium where the trophies they win
	are put on show. This file is the catalogue: the stadiums you can own,
	what they cost, and the ways you can customise them.

	Both the server (which checks every purchase and change) and the
	players' screens (which draw the stadium) read it. It uses no Roblox
	APIs, so the tests can load it outside Studio.

	SELLING A STADIUM FOR ROBUX
	Each paid stadium is a Game Pass. Create the passes on the Creator
	Dashboard (see README, "Selling stadiums for Robux") and paste each
	pass's ID into `gamePassId` below. While an ID is 0 the stadium shows
	"Coming soon" in the live game, and in Studio you can unlock it for
	free to test it (Studio unlocks are never saved).

	The three paid stadiums are original grounds, modelled on the size and
	layout of a compact coastal ground, a big Victorian-era city ground with
	a huge single-tier end, and a giant modern three-tier ground. They have
	made-up names and no club crests, sponsors or club branding.
]]

export type StadiumId = "rec" | "harbour" | "foundry" | "crown"

export type Stadium = {
	id: StadiumId,
	tier: number, -- 0 = free starter, 1 = low, 2 = mid, 3 = high
	name: string,
	blurb: string,
	capacity: string, -- how big it feels, shown on the card
	gamePassId: number, -- 0 = not on sale yet
	suggestedPrice: number, -- Robux, only a suggestion for when you make the pass
}

-- Colours are plain {r, g, b} so this file runs without Roblox.
export type RGB = { number }

export type Choice = {
	name: string,
	rgb: RGB?, -- colour options
	needsTier: number, -- best stadium tier you must own to use it
}

export type Custom = {
	seats: number,
	accent: number,
	pitch: number,
	lights: number,
}

export type CustomKey = "seats" | "accent" | "pitch" | "lights"

-- What the server sends a screen so it can draw someone's stadium.
export type View = {
	ownerId: number,
	ownerName: string,
	isMine: boolean,
	stadium: StadiumId,
	custom: Custom,
	trophies: { number }, -- count per trophy tier (Config.TIERS order)
	owned: { [string]: boolean }?, -- only in your own view
	testUnlocks: { [string]: boolean }?, -- Studio-only free unlocks (not saved)
	visitable: { { userId: number, name: string } }?, -- other players here
	open: boolean?, -- open the stadium screen to show this (a visit started elsewhere)
}

local Stadiums = {}

Stadiums.LIST = table.freeze({
	{
		id = "rec",
		tier = 0,
		name = "Rec Ground",
		blurb = "Where every career starts. One little stand and a lot of ambition.",
		capacity = "Sunday league",
		gamePassId = 0,
		suggestedPrice = 0,
	},
	{
		id = "harbour",
		tier = 1,
		name = "Harbourside Ground",
		blurb = "A tight, noisy seaside ground. Four separate stands right on top of the pitch.",
		capacity = "About 11,000 seats",
		gamePassId = 0, -- TODO: paste your Game Pass ID here
		suggestedPrice = 149,
	},
	{
		id = "foundry",
		tier = 2,
		name = "Foundry Park",
		blurb = "A grand old city ground. A huge single-tier end behind a red-brick gabled front.",
		capacity = "About 42,000 seats",
		gamePassId = 0, -- TODO: paste your Game Pass ID here
		suggestedPrice = 399,
	},
	{
		id = "crown",
		tier = 3,
		name = "Crown Hill Arena",
		blurb = "A giant. A towering three-tier main stand and a vast single-tier end they call The Hill.",
		capacity = "About 61,000 seats",
		gamePassId = 0, -- TODO: paste your Game Pass ID here
		suggestedPrice = 999,
	},
} :: { Stadium })

Stadiums.FREE = "rec" :: StadiumId

Stadiums.OPTIONS = table.freeze({
	seats = {
		{ name = "Graphite", rgb = { 58, 62, 72 }, needsTier = 0 },
		{ name = "Navy", rgb = { 28, 44, 86 }, needsTier = 0 },
		{ name = "Royal", rgb = { 36, 78, 190 }, needsTier = 0 },
		{ name = "Sky", rgb = { 110, 180, 235 }, needsTier = 0 },
		{ name = "Emerald", rgb = { 30, 140, 84 }, needsTier = 1 },
		{ name = "Crimson", rgb = { 176, 30, 42 }, needsTier = 1 },
		{ name = "Amber", rgb = { 240, 170, 30 }, needsTier = 2 },
		{ name = "Snow", rgb = { 235, 238, 244 }, needsTier = 2 },
	},
	accent = {
		{ name = "Lime", rgb = { 212, 255, 58 }, needsTier = 0 },
		{ name = "Mint", rgb = { 110, 255, 196 }, needsTier = 0 },
		{ name = "Ice", rgb = { 150, 210, 255 }, needsTier = 0 },
		{ name = "Gold", rgb = { 255, 205, 70 }, needsTier = 1 },
		{ name = "Flame", rgb = { 255, 120, 50 }, needsTier = 1 },
		{ name = "Violet", rgb = { 180, 110, 255 }, needsTier = 2 },
		{ name = "Rose", rgb = { 255, 90, 160 }, needsTier = 3 },
	},
	pitch = {
		{ name = "Stripes", needsTier = 0 },
		{ name = "Plain", needsTier = 0 },
		{ name = "Wide stripes", needsTier = 1 },
		{ name = "Checks", needsTier = 2 },
		{ name = "Rings", needsTier = 3 },
	},
	lights = {
		{ name = "Warm", rgb = { 255, 236, 200 }, needsTier = 0 },
		{ name = "Daylight", rgb = { 235, 245, 255 }, needsTier = 0 },
		{ name = "Accent", needsTier = 2 }, -- lights in your accent colour
		{ name = "Party", needsTier = 3 }, -- floodlights cycle through colours
	},
} :: { [string]: { Choice } })

Stadiums.KEYS = table.freeze({ "seats", "accent", "pitch", "lights" } :: { CustomKey })

Stadiums.DEFAULT_CUSTOM = table.freeze({ seats = 1, accent = 1, pitch = 1, lights = 1 } :: Custom)

function Stadiums.byId(id: string): Stadium?
	for _, s in Stadiums.LIST do
		if s.id == id then
			return s
		end
	end
	return nil
end

function Stadiums.isKey(key: unknown): boolean
	return key == "seats" or key == "accent" or key == "pitch" or key == "lights"
end

-- Highest stadium tier in an owned set (the free stadium is always owned).
function Stadiums.bestTier(owned: { [string]: boolean }): number
	local best = 0
	for _, s in Stadiums.LIST do
		if (owned[s.id] or s.tier == 0) and s.tier > best then
			best = s.tier
		end
	end
	return best
end

-- Can someone whose best stadium is `bestTier` pick option `value` for `key`?
function Stadiums.optionAllowed(key: string, value: unknown, bestTier: number): boolean
	if not Stadiums.isKey(key) or typeof(value) ~= "number" then
		return false
	end
	local choices = Stadiums.OPTIONS[key]
	local n = value :: number
	if n ~= math.floor(n) or n < 1 or n > #choices then
		return false
	end
	return choices[n].needsTier <= bestTier
end

-- Any stored or sent customisation -> a valid one (bad values go back to the default).
function Stadiums.cleanCustom(raw: unknown, bestTier: number): Custom
	local out = table.clone(Stadiums.DEFAULT_CUSTOM) :: Custom
	if typeof(raw) == "table" then
		local t = raw :: { [any]: any }
		for _, key in Stadiums.KEYS do
			if Stadiums.optionAllowed(key, t[key], bestTier) then
				(out :: any)[key] = t[key]
			end
		end
	end
	return out
end

return Stadiums
