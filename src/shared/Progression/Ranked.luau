--!strict
--[[
	Ranked: divisions and rating changes.

	Everyone starts at 1000 rating. After each ranked round, every player is
	compared with every other player in it (Elo, like chess): beating someone
	rated higher than you gains more than beating someone rated lower.

	Divisions are named after the trophy tiers, so the league theme carries on.
]]

-- (works in Roblox and in the command-line tests)
local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

local Ranked = {}

export type Division = { name: string, min: number, color: string }

Ranked.DIVISIONS = {
	{ name = "Sunday League", min = 0, color = "#8C96AA" },
	{ name = "County Cup", min = 900, color = "#C48458" },
	{ name = "Regional Shield", min = 1000, color = "#B0BAC8" },
	{ name = "Second Tier", min = 1100, color = "#78C8FF" },
	{ name = "Top Flight", min = 1200, color = "#BE78FF" },
	{ name = "Continental Shield", min = 1325, color = "#FF963C" },
	{ name = "Continental Cup", min = 1450, color = "#96D2FF" },
	{ name = "World Crown", min = 1600, color = "#FFCD46" },
} :: { Division }

function Ranked.division(rating: number): (Division, number)
	local index = 1
	for i, d in Ranked.DIVISIONS do
		if rating >= d.min then
			index = i
		end
	end
	return Ranked.DIVISIONS[index], index
end

--[[
	ratings: everyone's rating before the round
	scores:  their points this round (same order). A score of -1 means they
	         left early: they lose to everyone.
	Returns the change for each player, rounded to whole numbers.
]]
function Ranked.changes(ratings: { number }, scores: { number }): { number }
	local n = #ratings
	local out = table.create(n, 0)
	if n < 2 then
		return out
	end
	local k = Settings.RANKED.K / (n - 1)
	for i = 1, n do
		local total = 0
		for j = 1, n do
			if i ~= j then
				local expected = 1 / (1 + 10 ^ ((ratings[j] - ratings[i]) / 400))
				local actual = if scores[i] > scores[j] then 1 elseif scores[i] == scores[j] then 0.5 else 0
				total += actual - expected
			end
		end
		out[i] = math.floor(k * total + 0.5)
	end
	return out
end

return Ranked
