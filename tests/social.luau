--[[
	Tests for the social rules that don't need Roblox Studio: who gets the
	invite welcome gift, when an inviter is paid, milestones, and launch data.

	Run from the repo folder:   luau tests/social.luau
]]

local Settings = require("../src/shared/Social/Settings")
local Rules = require("../src/shared/Social/Rules")
local Catalog = require("../src/shared/Progression/Catalog")

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: string?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL: " .. name .. (if detail then " (" .. detail .. ")" else ""))
	end
end

-- Welcome gift ----------------------------------------------------------------------
check("new player invited by someone gets the gift", Rules.welcomeEligible(0, 0, 111, 222))
check("no inviter, no gift", not Rules.welcomeEligible(0, 0, 0, 222))
check("can't invite yourself", not Rules.welcomeEligible(0, 0, 222, 222))
check("players who've played before don't get it", not Rules.welcomeEligible(3, 0, 111, 222))
check("only once", not Rules.welcomeEligible(0, 111, 111, 222))

-- Paying inviters ----------------------------------------------------------------------
local state = { friends = {}, rewardDay = -1, rewardedToday = 0 }
check("first friend pays", Rules.inviterPayout(state, 1, 2, 100) == "ok")
Rules.recordPayout(state, 2, 100)
check("same friend never pays twice", Rules.inviterPayout(state, 1, 2, 100) == "already")
check("yourself never pays", Rules.inviterPayout(state, 1, 1, 100) == "self")
for id = 3, Settings.INVITES.PER_DAY + 1 do
	check("pays up to the daily cap", Rules.inviterPayout(state, 1, id, 100) == "ok")
	Rules.recordPayout(state, id, 100)
end
check("daily cap", Rules.inviterPayout(state, 1, 999, 100) == "daily")
check("cap resets the next day", Rules.inviterPayout(state, 1, 999, 101) == "ok")

local full = { friends = {}, rewardDay = -1, rewardedToday = 0 }
for id = 1, Settings.INVITES.MAX_REWARDED do
	full.friends[tostring(1000 + id)] = true
end
check("lifetime cap", Rules.inviterPayout(full, 1, 5, 100) == "cap")

-- Milestones -------------------------------------------------------------------------------
check("first friend unlocks the first milestone", #Rules.milestonesBetween(0, 1) == 1)
check("no milestone between 1 and 2", #Rules.milestonesBetween(1, 2) == 0)
local nextM = Rules.nextMilestone(0)
check("next milestone from 0", nextM ~= nil and nextM.friends == 1)
check("all milestones done", Rules.nextMilestone(1000) == nil)
for _, m in Settings.INVITES.MILESTONES do
	local item = Catalog.get(m.item)
	check("milestone item exists: " .. m.item, item ~= nil and item.invites == m.friends)
end
for _, item in Catalog.items do
	if item.invites then
		local found = false
		for _, m in Settings.INVITES.MILESTONES do
			found = found or m.item == item.id
		end
		check("invite item is a milestone: " .. item.id, found)
	end
end

-- Launch data ---------------------------------------------------------------------------
check("duel launch data", Rules.launchKind({ k = "duel" }) == "duel")
check("party launch data", Rules.launchKind({ k = "party" }) == "party")
check("junk launch data", Rules.launchKind({ k = "coins" }) == nil)
check("not a table", Rules.launchKind("duel") == nil)
check("nil", Rules.launchKind(nil) == nil)

print(("\n%d passed, %d failed"):format(passed, failed))
if failed > 0 then
	error("tests failed")
end
