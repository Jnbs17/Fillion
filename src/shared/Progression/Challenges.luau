--!strict
--[[
	Daily challenges: three small goals a day, the same for everyone.
	Progress counts automatically while you play; rewards pay out the moment
	a goal is reached.

	stat  what counts towards it:
	  rounds   finish a round (any mode)
	  correct  a right answer
	  rare     a Premier League trophy or rarer (tier 4+)
	  win      top the table online or in ranked
	  daily    finish the Daily 7
	  points   points scored
	  ranked   finish a ranked round
]]

export type Challenge = { id: string, text: string, stat: string, goal: number, coins: number, xp: number }

local POOL: { Challenge } = {
	{ id = "rounds3", text = "Finish 3 rounds", stat = "rounds", goal = 3, coins = 60, xp = 60 },
	{ id = "rounds5", text = "Finish 5 rounds", stat = "rounds", goal = 5, coins = 90, xp = 90 },
	{ id = "correct10", text = "Get 10 answers right", stat = "correct", goal = 10, coins = 60, xp = 60 },
	{ id = "correct20", text = "Get 20 answers right", stat = "correct", goal = 20, coins = 100, xp = 100 },
	{ id = "rare2", text = "Win 2 Premier League trophies or rarer", stat = "rare", goal = 2, coins = 80, xp = 80 },
	{ id = "rare4", text = "Win 4 Premier League trophies or rarer", stat = "rare", goal = 4, coins = 120, xp = 120 },
	{ id = "win1", text = "Top the table in an online round", stat = "win", goal = 1, coins = 80, xp = 80 },
	{ id = "daily", text = "Finish today's Daily 7", stat = "daily", goal = 1, coins = 50, xp = 50 },
	{ id = "points300", text = "Score 300 points", stat = "points", goal = 300, coins = 70, xp = 70 },
	{ id = "points600", text = "Score 600 points", stat = "points", goal = 600, coins = 110, xp = 110 },
	{ id = "ranked2", text = "Finish 2 ranked rounds", stat = "ranked", goal = 2, coins = 90, xp = 90 },
}

local Challenges = {}
Challenges.POOL = POOL

function Challenges.get(id: string): Challenge?
	for _, c in POOL do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- Today's three, picked from the day number so every server agrees. Never
-- two with the same stat.
function Challenges.forDay(day: number): { Challenge }
	local out: { Challenge } = {}
	local usedStat: { [string]: boolean } = {}
	local state = (day * 2654435761) % 4294967296
	local tries = 0
	while #out < 3 and tries < 100 do
		tries += 1
		state = (state * 1103515245 + 12345) % 2147483648
		local c = POOL[(state % #POOL) + 1]
		if not usedStat[c.stat] then
			usedStat[c.stat] = true
			table.insert(out, c)
		end
	end
	return out
end

return Challenges
