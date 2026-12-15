--!strict
--[[
	Levels: turns total XP into a level.

	Level 1 -> 2 takes 100 XP, and each level after takes 40 XP more
	(level 10 -> 11 takes 460 XP). Change BASE and STEP to make levelling
	faster or slower.
]]

-- (works in Roblox and in the command-line tests)
local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

local Levels = {}

local BASE = 100
local STEP = 40

-- XP needed to go from `level` to `level + 1`.
function Levels.cost(level: number): number
	return BASE + STEP * (level - 1)
end

-- Total XP needed to reach `level` from zero.
function Levels.totalFor(level: number): number
	local n = level - 1
	return BASE * n + STEP * n * (n - 1) / 2
end

-- Returns level, XP into this level, XP this level needs (0 at max level).
function Levels.fromXp(xp: number): (number, number, number)
	local level = 1
	local rest = math.max(0, xp)
	while level < Settings.MAX_LEVEL and rest >= Levels.cost(level) do
		rest -= Levels.cost(level)
		level += 1
	end
	if level >= Settings.MAX_LEVEL then
		return Settings.MAX_LEVEL, 0, 0
	end
	return level, rest, Levels.cost(level)
end

return Levels
