--[[
	Tests for progression rules that don't need Roblox Studio: levels,
	ranked ratings, the calendar and events, challenges, the season pass,
	the cosmetics catalogue, and themed/daily question rounds.

	Run from the repo folder:   luau tests/progression.luau
]]

-- Same small Random stand-in as tests/run.luau
if Random == nil then
	local RandomShim = {}
	RandomShim.__index = RandomShim
	function RandomShim.new(seed: number?)
		local self = setmetatable({}, RandomShim)
		self.state = (seed or 1) % 2147483647
		if self.state <= 0 then
			self.state += 2147483646
		end
		return self
	end
	function RandomShim:NextNumber(): number
		self.state = (self.state * 16807) % 2147483647
		return self.state / 2147483647
	end
	function RandomShim:NextInteger(lo: number, hi: number): number
		return lo + math.floor(self:NextNumber() * (hi - lo + 1)) % (hi - lo + 1)
	end
	(getfenv() :: any).Random = RandomShim
end

local Settings = require("../src/shared/Progression/Settings")
local Levels = require("../src/shared/Progression/Levels")
local Ranked = require("../src/shared/Progression/Ranked")
local Calendar = require("../src/shared/Progression/Calendar")
local Challenges = require("../src/shared/Progression/Challenges")
local SeasonPass = require("../src/shared/Progression/SeasonPass")
local Catalog = require("../src/shared/Progression/Catalog")
local Playtime = require("../src/shared/Progression/Playtime")
local QuestionBank = require("../src/server/Game/QuestionBank")
local PlayerData = require("../src/server/Data/Players")

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: string?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. name .. (if detail then " (" .. detail .. ")" else ""))
	end
end

-- Levels ------------------------------------------------------------------------
check("start at level 1", (Levels.fromXp(0)) == 1)
check("99 XP is still level 1", (Levels.fromXp(99)) == 1)
check("100 XP is level 2", (Levels.fromXp(100)) == 2)
for level = 1, Settings.MAX_LEVEL - 1 do
	local got, into = Levels.fromXp(Levels.totalFor(level))
	check("exact XP lands on level " .. level, got == level and into == 0, tostring(got))
end
check("max level caps", (Levels.fromXp(10 ^ 9)) == Settings.MAX_LEVEL)

-- Ranked --------------------------------------------------------------------------
local even = Ranked.changes({ 1000, 1000 }, { 100, 50 })
check("even match: winner gains 16", even[1] == 16, tostring(even[1]))
check("even match: loser drops 16", even[2] == -16, tostring(even[2]))
local upset = Ranked.changes({ 900, 1300 }, { 80, 40 })
check("upset gains more", upset[1] > 16, tostring(upset[1]))
local favourite = Ranked.changes({ 1300, 900 }, { 80, 40 })
check("favourite gains less", favourite[1] < 16, tostring(favourite[1]))
local draw = Ranked.changes({ 1000, 1000, 1000 }, { 50, 50, 50 })
check("three-way draw changes nothing", draw[1] == 0 and draw[2] == 0 and draw[3] == 0)
local four = Ranked.changes({ 1000, 1100, 950, 1200 }, { 120, 80, 60, 10 })
local sum = 0
for _, c in four do
	sum += c
end
check("ratings roughly balance", math.abs(sum) <= 2, tostring(sum))
check("solo ranked changes nothing", Ranked.changes({ 1000 }, { 50 })[1] == 0)
check("1000 is Regional Shield", Ranked.division(1000).name == "Regional Shield")
check("0 is Sunday League", Ranked.division(0).name == "Sunday League")
check("2000 is World Crown", Ranked.division(2000).name == "World Crown")

-- Calendar --------------------------------------------------------------------------
local MON_14_DEC_2026 = 1797206400 -- 2026-12-14 00:00:00 UTC
check("week of 14 Dec 2026", Calendar.week(MON_14_DEC_2026) == 2971, tostring(Calendar.week(MON_14_DEC_2026)))
check("Sunday is the same week", Calendar.week(MON_14_DEC_2026 + 6 * 86400 + 86399) == 2971)
check("next Monday is a new week", Calendar.week(MON_14_DEC_2026 + 7 * 86400) == 2972)
check("season 1 starts 14 Dec 2026", Calendar.season(MON_14_DEC_2026) == 1)
check("season 1 lasts 14 days", Calendar.season(MON_14_DEC_2026 + 14 * 86400 - 1) == 1)
check("season 2 starts 14 days later", Calendar.season(MON_14_DEC_2026 + 14 * 86400) == 2)
check("season 3 starts 28 days later", Calendar.season(MON_14_DEC_2026 + 28 * 86400) == 3)
check("before launch is season 1", Calendar.season(MON_14_DEC_2026 - 86400) == 1)
check("seconds to next season mid-season", Calendar.secondsToNextSeason(MON_14_DEC_2026 + 3 * 86400 + 3600) == 11 * 86400 - 3600)
check("ranked season 1 lasts 8 weeks", Calendar.rankedSeason(MON_14_DEC_2026 + 8 * 7 * 86400 - 1) == 1)
check("ranked season 2 starts 8 weeks later", Calendar.rankedSeason(MON_14_DEC_2026 + 8 * 7 * 86400) == 2)
check("seconds to next ranked season", Calendar.secondsToNextRankedSeason(MON_14_DEC_2026) == 8 * 7 * 86400)
check("seconds to next week on Monday", Calendar.secondsToNextWeek(MON_14_DEC_2026) == 7 * 86400)
check("seconds to next season", Calendar.secondsToNextSeason(MON_14_DEC_2026) == 14 * 86400, tostring(Calendar.secondsToNextSeason(MON_14_DEC_2026)))
check("daily seed changes daily", Calendar.dailySeed(MON_14_DEC_2026) ~= Calendar.dailySeed(MON_14_DEC_2026 + 86400))
check("daily seed same all day", Calendar.dailySeed(MON_14_DEC_2026 + 10) == Calendar.dailySeed(MON_14_DEC_2026 + 86000))
local seenEvents = {}
for w = 0, #Calendar.EVENTS - 1 do
	seenEvents[Calendar.event(MON_14_DEC_2026 + w * 7 * 86400).id] = true
end
local eventCount = 0
for _ in seenEvents do
	eventCount += 1
end
check("every event comes round", eventCount == #Calendar.EVENTS)

-- Catalogue ---------------------------------------------------------------------------
for _, ev in Calendar.EVENTS do
	check("event has a limited trophy: " .. ev.id, Catalog.eventReward(ev.id) ~= nil)
end
for kind, id in Catalog.DEFAULTS do
	local item = Catalog.get(id)
	check("default exists and is free: " .. kind, item ~= nil and item.free == true and item.kind == kind)
end
for _, item in Catalog.items do
	local ways = 0
	for _, key in { "free", "level", "coins", "productId", "vip", "event", "season", "playtime", "invites" } do
		if (item :: any)[key] ~= nil then
			ways += 1
		end
	end
	check("one way to get " .. item.id, ways == 1, tostring(ways))
	if item.level then
		check("unlock level in range: " .. item.id, item.level >= 2 and item.level <= Settings.MAX_LEVEL)
	end
end

-- Season pass -----------------------------------------------------------------------------
local themeIds: { [string]: boolean } = {}
for n, theme in SeasonPass.THEMES do
	check("theme id is unique: " .. theme.id, not themeIds[theme.id])
	themeIds[theme.id] = true
	check("season n has theme n", SeasonPass.theme(n).id == theme.id)
	check("themes repeat", SeasonPass.theme(n + #SeasonPass.THEMES).id == theme.id)
	local ownItems = 0
	for tier = 1, Settings.SEASON.TIERS do
		local free, premium = SeasonPass.rewards(tier, n)
		for _, r in { free, premium } do
			if r.kind == "item" then
				local item = Catalog.get(r.id or "")
				check(`{theme.id} tier {tier} item exists`, item ~= nil and item.season == true, r.id)
				if item and item.theme then
					check(`{theme.id} tier {tier} item is this theme's`, item.theme == theme.id, r.id)
					ownItems += 1
				end
			else
				check(`{theme.id} tier {tier} amount`, (r.amount or 0) > 0)
			end
		end
	end
	check("theme has 5 own rewards: " .. theme.id, ownItems == 5, tostring(ownItems))
end
check("season 1 is Winter Cup", SeasonPass.theme(1).id == "winter")
local seasonItems = 0
for _, item in Catalog.items do
	if item.season then
		seasonItems += 1
		check("season item theme exists: " .. item.id, item.theme == nil or themeIds[item.theme] == true)
		local found = false
		for n = 1, #SeasonPass.THEMES do
			for tier = 1, Settings.SEASON.TIERS do
				local free, premium = SeasonPass.rewards(tier, n)
				if free.id == item.id or premium.id == item.id then
					found = true
				end
			end
		end
		check("season item is on a pass: " .. item.id, found)
	end
end
check("season items exist", seasonItems > 0)
check("tier 0 at 0 XP", SeasonPass.tier(0) == 0)
check("tier caps", SeasonPass.tier(10 ^ 9) == Settings.SEASON.TIERS)

-- Playtime rewards ---------------------------------------------------------------------------
check("no reward at 0 minutes", Playtime.reached(0) == 0)
check("first reward at 5 minutes", Playtime.reached(5 * 60) == 1)
check("all rewards after a long day", Playtime.reached(24 * 3600) == #Playtime.MILESTONES)
local lastMinutes = 0
for _, m in Playtime.MILESTONES do
	check("milestones go up", m.minutes > lastMinutes)
	lastMinutes = m.minutes
	if m.reward.kind == "item" then
		local item = Catalog.get(m.reward.id or "")
		check("playtime item exists: " .. tostring(m.reward.id), item ~= nil and item.playtime == true)
	else
		check("playtime amount", (m.reward.amount or 0) > 0)
	end
end
for _, item in Catalog.items do
	if item.playtime then
		local found = false
		for _, m in Playtime.MILESTONES do
			found = found or m.reward.id == item.id
		end
		check("playtime item is a reward: " .. item.id, found)
	end
	if item.kind == "font" then
		check("font has a name: " .. item.id, item.fontName ~= nil)
	end
end
check("Golden Answer stays out of ranked", Settings.HELPERS.rarest.modes.ranked == nil and Settings.HELPERS.rarest.modes.daily == nil)
check("hints stay out of ranked", Settings.HELPERS.hint.modes.ranked == nil and Settings.HELPERS.hint.modes.daily == nil)

-- Challenges ---------------------------------------------------------------------------------
for day = 20000, 20400 do
	local list = Challenges.forDay(day)
	check("three challenges a day", #list == 3, tostring(#list))
	local stats = {}
	for _, c in list do
		check("no repeated stat", not stats[c.stat])
		stats[c.stat] = true
	end
end
check("same day, same challenges", Challenges.forDay(20801)[1].id == Challenges.forDay(20801)[1].id)

-- Themed and daily rounds ----------------------------------------------------------------------
local bank = QuestionBank.build(PlayerData.players)
for _, ev in Calendar.EVENTS do
	local boostedKinds = 0
	for seed = 1, 60 do
		local round = QuestionBank.makeRound(bank, 7, Random.new(seed), ev.boosts)
		check(`{ev.id} round has 7`, #round == 7, tostring(#round))
		for _, q in round do
			if ev.boosts[q.kind] then
				boostedKinds += 1
			end
		end
	end
	check(`{ev.id} boosts show up`, boostedKinds > 60 * 1.5, tostring(boostedKinds))
end
local a = QuestionBank.makeRound(bank, 7, Random.new(Calendar.dailySeed(MON_14_DEC_2026)))
local b = QuestionBank.makeRound(bank, 7, Random.new(Calendar.dailySeed(MON_14_DEC_2026)))
local same = #a == #b
for i, q in a do
	same = same and b[i] ~= nil and b[i].key == q.key
end
check("Daily 7 is the same for everyone", same)

local avoid = {}
for _, q in a do
	avoid[q.key] = true
end
for seed = 1, 50 do
	local fresh = QuestionBank.makeRound(bank, 1, Random.new(seed), nil, avoid)[1]
	check("skip gives a new clue", fresh ~= nil and not avoid[fresh.key])
end
for _, q in a do
	local hint = QuestionBank.hint(bank, q, Random.new(3))
	check("hint text: " .. hint, string.find(hint, "surname starts with", 1, true) ~= nil)
end

print(("\n%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("tests failed")
end
