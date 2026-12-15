--!strict
--[[
	Season pass: 30 tiers, a free track and a premium track.

	You climb tiers with the XP you earn anywhere this season. Every tier has
	a free reward; premium owners also get the premium reward. Rewards are
	claimed from the Pass screen. A new season starts every
	Settings.SEASON.DAYS days and everyone starts again at tier 0.

	THEMES: every season has its own theme (THEMES below), with a name,
	colour and five cosmetics of its own on the pass. The themes take turns,
	then repeat. To add one: copy a theme, add its five items to Catalog.luau
	(season = true, theme = "<id>"), and put it in the list where it should run.

	Reward kinds: coins, hints, skips, rarest (Golden Answers), item (a Catalog id with season = true).
	To change rewards, edit REWARDS below: { tier, free, premium }.
]]

-- (works in Roblox and in the command-line tests)
local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

export type Reward = { kind: "coins" | "hints" | "skips" | "rarest" | "item", amount: number?, id: string? }

export type Theme = {
	id: string,
	name: string,
	emoji: string,
	color: string, -- hex, used on the Pass screen
	blurb: string,
	-- the theme's own rewards (Catalog ids)
	kit: string, -- tier 5, premium
	title: string, -- tier 10, free
	effect: string, -- tier 15, free
	celebration: string, -- tier 20, premium
	cabinet: string, -- tier 30, premium
}

local SeasonPass = {}

-- Season 1 (from 14 Dec 2026) is the first theme, season 2 the second, and so on.
SeasonPass.THEMES = {
	{ id = "winter", name = "Winter Cup", emoji = "❄️", color = "#9FDCFF", blurb = "Frozen pitches and ice-cold finishes.",
		kit = "kit_frost", title = "title_ice_cold", effect = "fx_snowburst", celebration = "cel_snow_angel", cabinet = "cab_ice" },
	{ id = "newyear", name = "New Year Kick-Off", emoji = "🎆", color = "#FFD75A", blurb = "A fresh start and fireworks at midnight.",
		kit = "kit_midnight_gold", title = "title_fresh_start", effect = "fx_sparkler", celebration = "cel_countdown", cabinet = "cab_champagne" },
	{ id = "night", name = "Night Match", emoji = "🌙", color = "#40F0BE", blurb = "Floodlights on. Neon kits under the stars.",
		kit = "kit_neon", title = "title_season_star", effect = "fx_stars", celebration = "cel_trophy_lift", cabinet = "cab_gold" },
	{ id = "street", name = "Street Football", emoji = "🧱", color = "#FF7A45", blurb = "Cages, concrete and nutmegs.",
		kit = "kit_graffiti", title = "title_street_legend", effect = "fx_spray", celebration = "cel_nutmeg", cabinet = "cab_concrete" },
	{ id = "golden", name = "Golden Era", emoji = "📻", color = "#E8B53A", blurb = "Collars up. The legends of the old days.",
		kit = "kit_retro", title = "title_old_school", effect = "fx_vintage", celebration = "cel_classic", cabinet = "cab_mahogany" },
	{ id = "spring", name = "Spring Derby", emoji = "🌱", color = "#7BE06A", blurb = "Fresh grass and the big local derbies.",
		kit = "kit_meadow", title = "title_fresh_legs", effect = "fx_blossom", celebration = "cel_pitch_invasion", cabinet = "cab_greenhouse" },
	{ id = "summer", name = "Summer Tournament", emoji = "☀️", color = "#FFB020", blurb = "Long evenings and summer tournaments.",
		kit = "kit_sunset", title = "title_suns_out", effect = "fx_heatwave", celebration = "cel_beach_party", cabinet = "cab_beach_hut" },
	{ id = "cosmic", name = "Cosmic Cup", emoji = "🪐", color = "#B48CFF", blurb = "Football from another galaxy.",
		kit = "kit_nebula", title = "title_out_of_this_world", effect = "fx_comet", celebration = "cel_lift_off", cabinet = "cab_starship" },
} :: { Theme }

function SeasonPass.theme(seasonNumber: number): Theme
	local n = #SeasonPass.THEMES
	return SeasonPass.THEMES[(math.max(1, seasonNumber) - 1) % n + 1]
end

-- Rewards that are the same every season.
local SPECIAL: { [number]: { free: Reward?, premium: Reward? } } = {
	[10] = { premium = { kind = "coins", amount = 500 } },
	[25] = { premium = { kind = "coins", amount = 1000 } },
	[28] = { premium = { kind = "rarest", amount = 2 } },
	[30] = { free = { kind = "item", id = "title_champion" } },
}

local function themed(theme: Theme, tier: number): (Reward?, Reward?)
	if tier == 5 then
		return nil, { kind = "item", id = theme.kit }
	elseif tier == 10 then
		return { kind = "item", id = theme.title }, nil
	elseif tier == 15 then
		return { kind = "item", id = theme.effect }, nil
	elseif tier == 20 then
		return nil, { kind = "item", id = theme.celebration }
	elseif tier == 30 then
		return nil, { kind = "item", id = theme.cabinet }
	end
	return nil, nil
end

-- Fills in the plain tiers: coins every tier, a hint every 3rd, a skip every 4th.
local function plainFree(tier: number): Reward
	if tier % 3 == 0 then
		return { kind = "hints", amount = 1 }
	end
	return { kind = "coins", amount = 40 + tier * 2 }
end

local function plainPremium(tier: number): Reward
	if tier % 4 == 0 then
		return { kind = "skips", amount = 2 }
	elseif tier % 3 == 0 then
		return { kind = "hints", amount = 2 }
	end
	return { kind = "coins", amount = 100 + tier * 5 }
end

-- The free and premium reward for a tier in a given season.
function SeasonPass.rewards(tier: number, seasonNumber: number): (Reward, Reward)
	local special = SPECIAL[tier]
	local themeFree, themePremium = themed(SeasonPass.theme(seasonNumber), tier)
	local free = themeFree or (special and special.free) or plainFree(tier)
	local premium = themePremium or (special and special.premium) or plainPremium(tier)
	return free, premium
end

-- Tier reached with this much season XP.
function SeasonPass.tier(seasonXp: number): number
	return math.min(Settings.SEASON.TIERS, math.floor(math.max(0, seasonXp) / Settings.SEASON.XP_PER_TIER))
end

return SeasonPass
