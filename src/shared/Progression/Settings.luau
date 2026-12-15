--!strict
--[[
	Progression and shop settings: XP, coins, streaks, ranked, helpers,
	and every Robux product and game pass.

	ROBUX IDS ARE PLACEHOLDERS (0). Until you put real ids in, the shop shows
	"Not on sale yet" for that item and nothing can be bought with Robux.
	How to get real ids: see "Selling things for Robux" in README.md.

	This file has no Roblox-only code so the tests can read it.
]]

local Settings = {
	-- Where player progress is saved. Changing the name starts everyone from
	-- scratch, so only change it on purpose.
	DATASTORE_NAME = "FillionProfile_v1",

	-- XP --------------------------------------------------------------------
	XP = {
		ROUND_PLAYED = 25, -- finishing any round
		PER_CORRECT = 10, -- each right answer...
		PER_TIER = 4, -- ...plus this much per trophy tier (World Crown = +28)
		ROUND_WIN = 50, -- topping the table online or in ranked
		DAILY_7 = 75, -- finishing today's Daily 7
		VIP_BONUS = 0.10, -- VIP pass: +10% XP
	},
	MAX_LEVEL = 100,

	-- Coins (the in-game currency for cosmetics) ------------------------------
	COINS = {
		PER_POINTS = 5, -- 1 coin for every 5 points scored in a round
		ROUND_WIN = 25,
		DAILY_7 = 40,
	},

	-- Daily 7 streak: coins for the Nth day in a row (day 7+ keeps paying day 7)
	STREAK_COINS = { 50, 60, 75, 90, 110, 130, 200 },
	STREAK_HINT_EVERY = 7, -- a free hint every 7 days of streak

	-- Helpers: a hint and a skip, each at most once per round.
	-- Never allowed in Ranked, the Daily 7 or duels, so those stay fair.
	HELPERS = {
		hint = { name = "Hint", modes = { solo = true, online = true, party = true }, coins = 60 },
		skip = { name = "Skip", modes = { solo = true }, coins = 80 }, -- swaps your clue, so solo only
		-- Golden Answer: locks in the rarest right answer for you (one use each)
		rarest = { name = "Golden Answer", modes = { solo = true, online = true, party = true }, coins = 250 },
	} :: { [string]: Helper },
	STARTING_TOKENS = { hint = 3, skip = 2, rarest = 1 },

	-- Playtime rewards count active minutes played today (see Playtime.luau).
	-- "Active" means you answered or pressed something in the last 3 minutes,
	-- so standing still earns nothing.
	PLAYTIME_ACTIVE_WINDOW = 180,

	-- Ranked ----------------------------------------------------------------
	RANKED = {
		MIN_LEVEL = 5, -- play a few rounds first
		START_RATING = 1000,
		K = 32, -- how fast ratings move
		LEAVE_PENALTY = 20, -- leaving a ranked round early costs this much rating
		SEASON_WEEKS = 8, -- ranked ratings ease back towards the start every 8 weeks
	},

	-- Season pass -------------------------------------------------------------
	SEASON = {
		DAYS = 14, -- a season lasts 14 days; each has its own theme (SeasonPass.luau)
		TIERS = 30,
		XP_PER_TIER = 150, -- season XP is the same XP you earn anywhere (about 3 rounds a day finishes the pass)
	},

	-- Leaderboards ------------------------------------------------------------
	LEADERBOARD_SIZE = 50,
	FRIENDS_LIMIT = 40, -- how many friends we look up for the friends board

	--[[
		Developer products: things you can buy more than once.
		Price is a suggestion; you set the real price on the Creator Dashboard.
	]]
	PRODUCTS = {
		coins_small = { id = 3746445792, name = "Bag of coins", coins = 500, robux = 49 },
		coins_medium = { id = 3746446007, name = "Crate of coins", coins = 1500, robux = 129 },
		coins_large = { id = 3746446200, name = "Vault of coins", coins = 5000, robux = 349 },
		hints_pack = { id = 3746446371, name = "5 hints", hints = 5, robux = 25 },
		skips_pack = { id = 3746446528, name = "5 skips", skips = 5, robux = 25 },
		golden_pack = { id = 3746446699, name = "3 Golden Answers", rarest = 3, robux = 59 },
		season_premium = { id = 3746446911, name = "Season pass (premium)", premium = true, robux = 199 },
	} :: { [string]: Product },

	--[[
		Game passes: bought once, kept forever.
		Private servers are not a pass: switch them on in the Creator Dashboard
		(see README.md).
	]]
	PASSES = {
		vip = { id = 2123561318, name = "VIP", robux = 199, perks = "Gold VIP title, +10% XP, a free hint every day" },
		doubleCoins = { id = 2126244333, name = "Double Coins", robux = 249, perks = "Earn twice the coins from every round" },
		extraStadiumSpace = {
			id = 0,
			name = "Extra Stadium Space",
			robux = 149,
			perks = "More room in your personal stadium",
			-- Off until the stadium feature supports extra space. See StadiumBridge.luau.
			hidden = true,
		},
	} :: { [string]: Pass },

	-- Stadium decorations in the shop stay hidden until the stadium feature
	-- can show them. Set to true once StadiumBridge has applyDecoration.
	STADIUM_EXTRAS_ENABLED = false,
}

export type Product = {
	id: number,
	name: string,
	robux: number,
	coins: number?,
	hints: number?,
	skips: number?,
	rarest: number?,
	premium: boolean?,
}

export type Helper = {
	name: string,
	modes: { [string]: boolean }, -- which match modes allow it
	coins: number, -- price in the shop
}

export type Pass = {
	id: number,
	name: string,
	robux: number,
	perks: string,
	hidden: boolean?,
}

return Settings
