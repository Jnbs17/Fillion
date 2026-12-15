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
	  background   the colour grade of the stadium behind the screens
	  weather      something falling over the screen (snow, leaves...)
	  font         the font every screen uses

	How you get it (one of)
	  free = true        everyone has it
	  level = n          unlocked at level n
	  coins = n          bought with coins in the shop
	  productId = n      bought with Robux (a developer product; 0 = not on sale yet)
	  vip = true         comes with the VIP pass
	  event = "id"       the limited trophy for finishing that week's event
	  season = true      a season pass reward (see SeasonPass.luau)
	  playtime = true    a playtime reward (see Playtime.luau)
	  invites = n        when n friends have joined from your invites (Social/Settings.luau)

	Colours are hex strings ("#C8FF2E") so this file runs outside Roblox.
	To add an item: copy a line, give it a new id, save.
]]

export type Kind = "title" | "kit" | "celebration" | "effect" | "cabinet" | "stadium" | "background" | "weather" | "font"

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
	playtime: boolean?,
	invites: number?,
	-- how it looks
	color: string?, -- kits, effects
	emoji: string?, -- celebrations, effects
	text: string?, -- celebrations
	top: string?, -- cabinets
	bottom: string?,
	led: string?,
	tint: string?, -- backgrounds: colour grade
	saturation: number?, -- backgrounds: -1 grey .. 1 vivid
	contrast: number?,
	brightness: number?,
	count: number?, -- weather: how many at once
	fontName: string?, -- fonts: an Enum.Font name, e.g. "FredokaOne"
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
	{ id = "title_wc_hero", kind = "title", name = "International Hero", event = "worldcup" },
	{ id = "title_derby", kind = "title", name = "Derby King", event = "derby" },
	{ id = "title_captain", kind = "title", name = "Captain", invites = 1 },
	{ id = "title_talisman", kind = "title", name = "Talisman", invites = 5 },
	{ id = "title_golden_boot", kind = "title", name = "Top Scorer", event = "goldenboot" },
	{ id = "title_globetrotter", kind = "title", name = "Globetrotter", event = "world" },
	{ id = "title_hall_of_fame", kind = "title", name = "Hall of Famer", event = "legends" },
	{ id = "title_utility", kind = "title", name = "Utility Player", event = "positions" },
	{ id = "title_season_star", kind = "title", name = "Season Star", season = true },
	{ id = "title_champion", kind = "title", name = "Season Champion", season = true },
	{ id = "title_regular", kind = "title", name = "Regular", playtime = true },
	{ id = "title_season_ticket", kind = "title", name = "Season Ticket Holder", playtime = true },
	{ id = "title_marathon", kind = "title", name = "Ninety-Minute Man", playtime = true },
	{ id = "title_quizmaster", kind = "title", name = "Quizmaster", coins = 3500 },
	{ id = "title_gaffer", kind = "title", name = "The Gaffer", level = 30 },

	-- Kits (name card colour)
	{ id = "kit_classic", kind = "kit", name = "Classic White", free = true, color = "#F6F8FC" },
	{ id = "kit_lime", kind = "kit", name = "Lime Away", coins = 500, color = "#C8FF2E" },
	{ id = "kit_sky", kind = "kit", name = "Sky Blue", coins = 500, color = "#78C8FF" },
	{ id = "kit_crimson", kind = "kit", name = "Crimson Home", coins = 800, color = "#FF5C7A" },
	{ id = "kit_squad", kind = "kit", name = "Squad Teal", invites = 3, color = "#2EE6D6" },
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

	-- Backgrounds (colour grade of the stadium behind the screens)
	{ id = "bg_night", kind = "background", name = "Night Match", free = true, tint = "#FFFFFF", saturation = 0, contrast = 0, brightness = 0 },
	{ id = "bg_golden", kind = "background", name = "Golden Hour", playtime = true, tint = "#FFD9A0", saturation = 0.15, contrast = 0.05, brightness = 0.03 },
	{ id = "bg_frost", kind = "background", name = "Frosty Evening", playtime = true, tint = "#C8E6FF", saturation = -0.15, contrast = 0.05, brightness = 0.02 },
	{ id = "bg_neon", kind = "background", name = "Neon Nights", coins = 1500, tint = "#E0B8FF", saturation = 0.35, contrast = 0.12, brightness = 0 },
	{ id = "bg_retro", kind = "background", name = "Retro Telly", coins = 1000, tint = "#F2EAD0", saturation = -0.6, contrast = 0.15, brightness = 0 },
	{ id = "bg_emerald", kind = "background", name = "Emerald Pitch", level = 16, tint = "#B8FFD0", saturation = 0.25, contrast = 0.05, brightness = 0.02 },

	-- Weather (falls over the screen)
	{ id = "wx_none", kind = "weather", name = "Clear Skies", free = true, emoji = "", count = 0 },
	{ id = "wx_snow", kind = "weather", name = "Snowfall", playtime = true, emoji = "❄", color = "#FFFFFF", count = 36 },
	{ id = "wx_leaves", kind = "weather", name = "Autumn Leaves", level = 18, emoji = "🍂", count = 18 },
	{ id = "wx_confetti", kind = "weather", name = "Confetti Shower", coins = 2000, emoji = "🎊", count = 16 },
	{ id = "wx_stars", kind = "weather", name = "Shooting Stars", productId = 0, robux = 79, emoji = "✦", color = "#FFE27A", count = 24 },

	-- Fonts (every screen)
	{ id = "font_builder", kind = "font", name = "Builder (standard)", free = true, fontName = "BuilderSans" },
	{ id = "font_fredoka", kind = "font", name = "Fredoka", playtime = true, fontName = "FredokaOne" },
	{ id = "font_arcade", kind = "font", name = "Arcade", playtime = true, fontName = "Arcade" },
	{ id = "font_oswald", kind = "font", name = "Oswald", coins = 800, fontName = "Oswald" },
	{ id = "font_bangers", kind = "font", name = "Bangers", coins = 1200, fontName = "Bangers" },
	{ id = "font_marker", kind = "font", name = "Marker", level = 22, fontName = "PermanentMarker" },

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

Catalog.KINDS = { "title", "kit", "celebration", "effect", "cabinet", "background", "weather", "font", "stadium" } :: { Kind }

-- What each kind starts as.
Catalog.DEFAULTS = {
	title = "title_rookie",
	kit = "kit_classic",
	celebration = "cel_confetti",
	effect = "fx_none",
	cabinet = "cab_carbon",
	background = "bg_night",
	weather = "wx_none",
	font = "font_builder",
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
