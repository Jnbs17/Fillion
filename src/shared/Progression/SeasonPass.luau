--!strict
--[[
	Season pass: 30 tiers, a free track and a premium track.

	You climb tiers with the XP you earn anywhere this season. Every tier has
	a free reward; premium owners also get the premium reward. Rewards are
	claimed from the Pass screen. A new season starts every
	Settings.SEASON.WEEKS weeks and everyone starts again at tier 0.

	Reward kinds: coins, hints, skips, rarest (Golden Answers), item (a Catalog id with season = true).
	To change rewards, edit REWARDS below: { tier, free, premium }.
]]

-- (works in Roblox and in the command-line tests)
local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

export type Reward = { kind: "coins" | "hints" | "skips" | "rarest" | "item", amount: number?, id: string? }

local SeasonPass = {}

local SPECIAL: { [number]: { free: Reward?, premium: Reward? } } = {
	[5] = { premium = { kind = "item", id = "kit_neon" } },
	[10] = { free = { kind = "item", id = "title_season_star" }, premium = { kind = "coins", amount = 500 } },
	[15] = { free = { kind = "item", id = "fx_stars" } },
	[20] = { premium = { kind = "item", id = "cel_trophy_lift" } },
	[25] = { premium = { kind = "coins", amount = 1000 } },
	[28] = { premium = { kind = "rarest", amount = 2 } },
	[30] = { free = { kind = "item", id = "title_champion" }, premium = { kind = "item", id = "cab_gold" } },
}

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

function SeasonPass.rewards(tier: number): (Reward, Reward)
	local special = SPECIAL[tier]
	local free = (special and special.free) or plainFree(tier)
	local premium = (special and special.premium) or plainPremium(tier)
	return free, premium
end

-- Tier reached with this much season XP.
function SeasonPass.tier(seasonXp: number): number
	return math.min(Settings.SEASON.TIERS, math.floor(math.max(0, seasonXp) / Settings.SEASON.XP_PER_TIER))
end

return SeasonPass
