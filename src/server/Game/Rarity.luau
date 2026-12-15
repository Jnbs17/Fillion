--!strict
--[[
	Rarity: how niche a right answer is, as a trophy tier from 1 (most
	common) to `tierCount` (rarest).

	Three things make an answer niche:
	  1. the player's fame (1 = household name ... 5 = deep cut)        55%
	  2. how obscure they are compared with the other right answers
	     to THIS clue ("Messi" for Argentina is the obvious pick)        45%
	  3. online only: other players giving the same answer pull it
	     down a step; being the only one to find it nudges it up

	Works the same solo and online, and needs no Roblox APIs (so it is tested
	outside Studio).
]]

local Rarity = {}

Rarity.FAME_WEIGHT = 0.55
Rarity.RELATIVE_WEIGHT = 0.45
Rarity.SHARED_PENALTY = 0.12 -- per extra player who gave the same answer
Rarity.UNIQUE_BONUS = 0.08 -- online: nobody else found it (and others got it right)

-- 0 (most famous of the right answers) .. 1 (most obscure of them)
function Rarity.relative(fameOf: (number) -> number, valid: { [number]: boolean }, id: number): number
	local mine = fameOf(id)
	local less, equal, total = 0, 0, 0
	for other in valid do
		total += 1
		local f = fameOf(other)
		if f < mine then
			less += 1
		elseif f == mine then
			equal += 1
		end
	end
	if total <= 1 then
		return 0.5
	end
	return math.clamp((less + (equal - 1) / 2) / (total - 1), 0, 1)
end

--[[
	sameCount:    how many players (including this one) gave this answer
	correctCount: how many players got this clue right
]]
function Rarity.score(fame: number, relative: number, sameCount: number, correctCount: number, online: boolean): number
	local niche = Rarity.FAME_WEIGHT * math.clamp((fame - 1) / 4, 0, 1) + Rarity.RELATIVE_WEIGHT * relative
	if online then
		if sameCount > 1 then
			niche -= Rarity.SHARED_PENALTY * (sameCount - 1)
		elseif correctCount > 1 then
			niche += Rarity.UNIQUE_BONUS
		end
	end
	return math.clamp(niche, 0, 1)
end

function Rarity.tier(niche: number, tierCount: number): number
	return math.clamp(math.floor(niche * tierCount) + 1, 1, tierCount)
end

return Rarity
