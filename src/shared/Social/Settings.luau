--!strict
--[[
	Social settings: the tutorial, parties, duels and friend invites.
	Change a number here, save, and Rojo syncs it into Studio.

	This file has no Roblox-only code so the tests can read it.
]]

local Settings = {
	-- Tutorial: shown once to new players (and any time from "How to play").
	TUTORIAL_COINS = 50, -- one-off thank-you for finishing it

	-- Parties: friends who play private rounds together in this server.
	PARTY = {
		MAX_SIZE = 8,
		INVITE_SECONDS = 60, -- how long a party invite stays open
		FRIEND_XP_BONUS = 0.10, -- +10% XP for a round with a Roblox friend (party or duel)
	},

	-- Duels: one round, 1v1. Top score wins, a tie is a draw.
	DUEL = {
		CHALLENGE_SECONDS = 20, -- how long a challenge stays open
	},

	--[[
		Friend invites. A friend who joins from your invite gets a welcome
		gift. You get a reward once they've played their first round (with
		at least one right answer), so alt accounts that just join and leave
		earn nothing. Each friend only ever counts once, and there are caps.
		Who invited whom comes from Roblox (Player:GetJoinData().ReferredByPlayerId),
		not from anything a player's screen sends.
	]]
	INVITES = {
		DATASTORE_NAME = "FillionReferrals_v1", -- rewards waiting for inviters in other servers
		WELCOME = { coins = 150, rarest = 1 } :: { [string]: number }, -- for the friend who joins (brand-new players only)
		PER_FRIEND = { coins = 200, hints = 1 } :: { [string]: number }, -- for the inviter, per friend
		MAX_REWARDED = 25, -- most friends that ever pay out
		PER_DAY = 5, -- most friends that pay out per day
		-- extra rewards when this many friends have joined (items in Catalog.luau, invites = n)
		MILESTONES = {
			{ friends = 1, item = "title_captain" },
			{ friends = 3, item = "kit_squad" },
			{ friends = 5, item = "title_talisman" },
		},
	},
}

return Settings
