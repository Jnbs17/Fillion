--!strict
--[[
	Playtime rewards: the longer you play today, the more you unlock.

	Minutes count while you're active (answering, pressing buttons), and the
	count resets at midnight UTC. Progress is saved, so leaving early never
	loses minutes already played.

	Item rewards are given once. If you already own one, you get
	ALREADY_OWNED_COINS instead, so every day still pays.

	To change the rewards, edit MILESTONES: { minutes, reward }.
	Reward kinds are the same as the season pass: coins, hints, skips,
	rarest (Golden Answers), item (a Catalog id).
]]

-- (same shape as SeasonPass.Reward)
export type Reward = { kind: "coins" | "hints" | "skips" | "rarest" | "item", amount: number?, id: string? }
export type Milestone = { minutes: number, reward: Reward }

local Playtime = {}

Playtime.ALREADY_OWNED_COINS = 150

Playtime.MILESTONES = {
	{ minutes = 5, reward = { kind = "coins", amount = 100 } },
	{ minutes = 10, reward = { kind = "rarest", amount = 1 } },
	{ minutes = 15, reward = { kind = "item", id = "title_regular" } },
	{ minutes = 20, reward = { kind = "item", id = "bg_golden" } },
	{ minutes = 30, reward = { kind = "item", id = "wx_snow" } },
	{ minutes = 40, reward = { kind = "hints", amount = 2 } },
	{ minutes = 50, reward = { kind = "item", id = "font_fredoka" } },
	{ minutes = 60, reward = { kind = "rarest", amount = 2 } },
	{ minutes = 75, reward = { kind = "item", id = "bg_frost" } },
	{ minutes = 90, reward = { kind = "item", id = "title_season_ticket" } },
	{ minutes = 120, reward = { kind = "item", id = "font_arcade" } },
	{ minutes = 150, reward = { kind = "item", id = "title_marathon" } },
	{ minutes = 180, reward = { kind = "coins", amount = 500 } },
} :: { Milestone }

-- How many milestones `seconds` of play reaches.
function Playtime.reached(seconds: number): number
	local n = 0
	for i, m in Playtime.MILESTONES do
		if seconds >= m.minutes * 60 then
			n = i
		end
	end
	return n
end

return Playtime
