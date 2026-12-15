--!strict
--[[
	Shapes of the progression messages the server sends to players' screens.
	Only types live here: nothing runs.
]]

export type ChallengeView = {
	id: string,
	text: string,
	progress: number,
	goal: number,
	done: boolean,
	coins: number,
	xp: number,
}

export type Snapshot = {
	loaded: boolean,
	offline: boolean, -- Studio without API access: progress isn't saved

	level: number,
	xp: number,
	xpInto: number,
	xpNeeded: number,
	coins: number,
	tokens: { hint: number, skip: number, rarest: number },

	playtime: {
		seconds: number, -- active play today
		reached: number, -- milestones reached today
		total: number, -- milestones in a day
		nextMinutes: number?, -- the next milestone (nil = all done today)
		nextReward: string?, -- what it gives, in words
	},

	streak: number,
	bestStreak: number,
	dailyDone: boolean, -- finished today's Daily 7
	dailyScore: number?,
	challenges: { ChallengeView },

	ranked: {
		rating: number,
		division: string,
		divisionColor: string,
		games: number,
		wins: number,
		unlocked: boolean,
		minLevel: number,
		available: boolean, -- false in private servers
	},

	weeklyPoints: number,

	event: {
		id: string,
		name: string,
		blurb: string,
		emoji: string,
		color: string,
		rounds: number,
		goal: number,
		done: boolean,
		rewardName: string,
		xp: number,
	},

	season: {
		number: number,
		tier: number,
		seasonXp: number,
		xpPerTier: number,
		tiers: number,
		premium: boolean,
		claimedFree: { number },
		claimedPremium: { number },
		endsIn: number, -- seconds
	},

	inventory: { string },
	equipped: { [string]: string },
	passes: { [string]: boolean },
	stats: { rounds: number, wins: number, correct: number, worldCups: number },
}

export type Notice = {
	kind: "levelUp" | "reward" | "streak" | "event" | "unlock" | "info" | "error" | "rating" | "purchase",
	title: string,
	body: string?,
	color: string?,
}

export type BoardRow = {
	rank: number,
	userId: number,
	name: string,
	value: number,
	hasStadium: boolean?,
}

export type Board = {
	board: "weekly" | "daily" | "ranked",
	scope: "global" | "friends",
	rows: { BoardRow },
	mine: number?,
	resetsIn: number?,
	note: string?,
}

return {}
