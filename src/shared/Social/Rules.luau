--!strict
--[[
	Social rules with no Roblox calls in them, so tests can check them:
	who gets an invite reward, which milestone comes next, and reading the
	launch data that rides along with an invite.
]]

local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

local Rules = {}

-- The bit of a player's invite state that decides an inviter's reward.
export type InviterState = {
	friends: { [string]: boolean }, -- friends that already paid out (userId as text)
	rewardDay: number, -- day number of the last payout
	rewardedToday: number,
}

export type Payout = "ok" | "already" | "cap" | "daily" | "self"

--[[
	Should a player who just joined get the welcome gift? Only brand-new
	players (no rounds played, never referred before), invited by someone else.
]]
function Rules.welcomeEligible(roundsPlayed: number, referredBy: number, inviterId: number, selfId: number): boolean
	return inviterId > 0 and inviterId ~= selfId and referredBy == 0 and roundsPlayed == 0
end

--[[
	May an inviter be paid for `friendId`? Each friend counts once ever,
	with a lifetime cap and a daily cap.
]]
function Rules.inviterPayout(state: InviterState, inviterId: number, friendId: number, today: number): Payout
	if friendId == inviterId or friendId <= 0 then
		return "self"
	end
	if state.friends[tostring(friendId)] then
		return "already"
	end
	local count = 0
	for _ in state.friends do
		count += 1
	end
	if count >= Settings.INVITES.MAX_REWARDED then
		return "cap"
	end
	if state.rewardDay == today and state.rewardedToday >= Settings.INVITES.PER_DAY then
		return "daily"
	end
	return "ok"
end

-- Record a payout (after inviterPayout said "ok").
function Rules.recordPayout(state: InviterState, friendId: number, today: number)
	state.friends[tostring(friendId)] = true
	if state.rewardDay ~= today then
		state.rewardDay = today
		state.rewardedToday = 0
	end
	state.rewardedToday += 1
end

-- Milestone items reached by going from `before` to `after` friends.
function Rules.milestonesBetween(before: number, after: number): { string }
	local out = {}
	for _, m in Settings.INVITES.MILESTONES do
		if m.friends > before and m.friends <= after then
			table.insert(out, m.item)
		end
	end
	return out
end

-- The next milestone above `count`, or nil when all are done.
function Rules.nextMilestone(count: number): { friends: number, item: string }?
	for _, m in Settings.INVITES.MILESTONES do
		if m.friends > count then
			return m
		end
	end
	return nil
end

--[[
	Launch data rides along with an invite ({"k":"duel"}). Anyone can make
	up launch data, so it only ever picks which pop-up to show, never a reward.
	`decoded` is the JSON-decoded value (or anything else).
]]
function Rules.launchKind(decoded: unknown): ("party" | "duel")?
	if typeof(decoded) ~= "table" then
		return nil
	end
	local k = (decoded :: any).k
	if k == "duel" then
		return "duel"
	elseif k == "party" then
		return "party"
	end
	return nil
end

return Rules
