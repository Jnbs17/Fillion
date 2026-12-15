--!strict
--[[
	Catalog: every cosmetic in the game.

	kind
	  title        words shown under your name ("Anorak", "Tactician")
	  kit          the colour of your name card in matches
	  celebration  what plays when you win a round
	  effect       what bursts out when you lock in an answer
	  cabinet      the look of your trophy cabinet
	  stadium      stadium decorations (hidden until stadiums support them)

	How you get it (one of)
	  free = true        everyone has it
	  level = n          unlocked at level n
	  coins = n          bought with coins in the shop
	  productId = n      bought with Robux (a developer product; 0 = not on sale yet)
	  vip = true         comes with the VIP pass
	  event = "id"       the limited trophy for finishing that week's event
	  season = true      a season pass reward (see SeasonPass.luau)

	Colours are hex strings ("#C8FF2E") so this file runs outside Roblox.
	To add an item: copy a line, give it a new id, save.
]]

export type Kind = "title" | "kit" | "celebration" | "effect" | "cabinet" | "stadium"

export type Item = {
	id: string,
	kind: Kind,
	name: string,
	-- how to get it
	free: boolean?,
	level: number?,
	coins: number?,
	productId: number?,
	robux: number?, -- suggested price, shown until the product id is set
	vip: boolean?,
	event: string?,
	season: boolean?,
	-- how it looks
	color: string?, -- kits, effects
	emoji: string?, -- celebrations, effects
	text: string?, -- celebrations
	top: string?, -- cabinets
	bottom: string?,
	led: string?,
}

local ITEMS: { Item } = {
	-- Titles
	{ id = "title_rookie", kind = "title", name = "Rookie", free = true },
	{ id = "title_scout", kind = "title", name = "Scout", level = 5 },
	{ id = "title_anorak", kind = "title", name = "Anorak", level = 10 },
	{ id = "title_tactician", kind = "title", name = "Tactician", level = 20 },
	{ id = "title_encyclopedia", kind = "title", name = "Walking Encyclopedia", level = 35 },
	{ id = "title_legend", kind = "title", name = "Fillion Legend", level = 50 },
	{ id = "title_pundit", kind = "title", name = "Pundit", coins = 2000 },
	{ id = "title_vip", kind = "title", name = "VIP", vip = true },
	{ id = "title_wc_hero", kind = "title", name = "World Cup Hero", event = "worldcup" },
	{ id = "title_derby", kind = "title", name = "Derby King", event = "derby" },
	{ id = "title_golden_boot", kind = "title", name = "Golden Boot", event = "goldenboot" },
	{ id = "title_globetrotter", kind = "title", name = "Globetrotter", event = "world" },
	{ id = "title_hall_of_fame", kind = "title", name = "Hall of Famer", event = "legends" },
	{ id = "title_utility", kind = "title", name = "Utility Player", event = "positions" },
	{ id = "title_season_star", kind = "title", name = "Season Star", season = true },
	{ id = "title_champion", kind = "title", name = "Season Champion", season = true },

	-- Kits (name card colour)
	{ id = "kit_classic", kind = "kit", name = "Classic White", free = true, color = "#F6F8FC" },
	{ id = "kit_lime", kind = "kit", name = "Lime Away", coins = 500, color = "#C8FF2E" },
	{ id = "kit_sky", kind = "kit", name = "Sky Blue", coins = 500, color = "#78C8FF" },
	{ id = "kit_crimson", kind = "kit", name = "Crimson Home", coins = 800, color = "#FF5C7A" },
	{ id = "kit_royal", kind = "kit", name = "Royal Purple", coins = 800, color = "#8466FF" },
	{ id = "kit_orange", kind = "kit", name = "Total Orange", level = 12, color = "#FF963C" },
	{ id = "kit_gold", kind = "kit", name = "Golden Kit", level = 25, color = "#FFCD46" },
	{ id = "kit_neon", kind = "kit", name = "Neon Third Kit", season = true, color = "#40F0BE" },
	{ id = "kit_galaxy", kind = "kit", name = "Galaxy Kit", productId = 0, robux = 99, color = "#B48CFF" },

	-- Celebrations (when you win a round)
	{ id = "cel_confetti", kind = "celebration", name = "Confetti", free = true, emoji = "🎉", text = "WINNER!" },
	{ id = "cel_flares", kind = "celebration", name = "Flares", level = 15, emoji = "🔥", text = "ON FIRE!" },
	{ id = "cel_fireworks", kind = "celebration", name = "Fireworks", coins = 1200, emoji = "🎆", text = "WHAT A ROUND!" },
	{ id = "cel_goat", kind = "celebration", name = "Greatest of All Time", level = 40, emoji = "🐐", text = "THE GOAT!" },
	{ id = "cel_ticker", kind = "celebration", name = "Ticker Tape", productId = 0, robux = 79, emoji = "🎊", text = "CHAMPIONS!" },
	{ id = "cel_trophy_lift", kind = "celebration", name = "Trophy Lift", season = true, emoji = "🏆", text = "LIFT IT HIGH!" },

	-- Answer effects (when you lock in)
	{ id = "fx_none", kind = "effect", name = "Clean", free = true, emoji = "", color = "#C8FF2E" },
	{ id = "fx_flame", kind = "effect", name = "Flame", level = 8, emoji = "🔥", color = "#FF963C" },
	{ id = "fx_spark", kind = "effect", name = "Sparks", coins = 600, emoji = "✨", color = "#FFCD46" },
	{ id = "fx_ice", kind = "effect", name = "Ice Cold", coins = 900, emoji = "❄️", color = "#78C8FF" },
	{ id = "fx_stars", kind = "effect", name = "Starboy", season = true, emoji = "⭐", color = "#FFE27A" },
	{ id = "fx_lightning", kind = "effect", name = "Lightning", productId = 0, robux = 79, emoji = "⚡", color = "#B48CFF" },

	-- Trophy cabinet skins
	{ id = "cab_carbon", kind = "cabinet", name = "Carbon", free = true, top = "#181D2A", bottom = "#080A10", led = "#C8FF2E" },
	{ id = "cab_oak", kind = "cabinet", name = "Oak Boardroom", coins = 1500, top = "#5A3A22", bottom = "#24160C", led = "#FFCD46" },
	{ id = "cab_marble", kind = "cabinet", name = "Marble Hall", level = 30, top = "#5C6270", bottom = "#1E2128", led = "#F6F8FC" },
	{ id = "cab_neon", kind = "cabinet", name = "Neon Arcade", productId = 0, robux = 99, top = "#2A1048", bottom = "#0A0418", led = "#FF5CD6" },
	{ id = "cab_gold", kind = "cabinet", name = "Gold Vault", season = true, top = "#5C4610", bottom = "#1C1404", led = "#FFCD46" },

	-- Stadium decorations (shown in the shop once Settings.STADIUM_EXTRAS_ENABLED is true)
	{ id = "deco_banners", kind = "stadium", name = "Club Banners", coins = 1000 },
	{ id = "deco_flags", kind = "stadium", name = "Corner Flags", coins = 600 },
	{ id = "deco_fireworks", kind = "stadium", name = "Roof Fireworks", productId = 0, robux = 129 },
}

local Catalog = {}

Catalog.items = ITEMS
Catalog.byId = {} :: { [string]: Item }
for _, item in ITEMS do
	assert(Catalog.byId[item.id] == nil, "duplicate catalog id " .. item.id)
	Catalog.byId[item.id] = item
end

Catalog.KINDS = { "title", "kit", "celebration", "effect", "cabinet", "stadium" } :: { Kind }

-- What each kind starts as.
Catalog.DEFAULTS = {
	title = "title_rookie",
	kit = "kit_classic",
	celebration = "cel_confetti",
	effect = "fx_none",
	cabinet = "cab_carbon",
} :: { [string]: string }

function Catalog.get(id: string): Item?
	return Catalog.byId[id]
end

-- Items that unlock by reaching `level` (exactly), for level-up rewards.
function Catalog.unlockedAt(level: number): { Item }
	local out = {}
	for _, item in ITEMS do
		if item.level == level then
			table.insert(out, item)
		end
	end
	return out
end

-- The robux item sold under a developer product id (ids of 0 never match).
function Catalog.byProductId(productId: number): Item?
	if productId == 0 then
		return nil
	end
	for _, item in ITEMS do
		if item.productId == productId then
			return item
		end
	end
	return nil
end

-- The event's limited trophy (a title).
function Catalog.eventReward(eventId: string): Item?
	for _, item in ITEMS do
		if item.event == eventId then
			return item
		end
	end
	return nil
end

return Catalog
