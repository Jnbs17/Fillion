--!strict
--[[
	Calendar: days, weeks, seasons and the themed weekly events.

	Everything runs on UTC so every server agrees.
	  * a day starts at 00:00 UTC (Daily 7, daily challenges, streaks)
	  * a week starts Monday 00:00 UTC (weekly leaderboards, events)
	  * a season pass season is Settings.SEASON.DAYS days, each with its own theme
	  * a ranked season is Settings.RANKED.SEASON_WEEKS weeks

	Pass `os.time()` in. No Roblox-only code here, so it can be tested.
]]

-- (works in Roblox and in the command-line tests)
local Settings = if script then require(script.Parent.Settings) else (require :: any)("./Settings")

local Calendar = {}

local DAY = 86400
local WEEK = 7 * DAY
local MONDAY_OFFSET = 4 * DAY -- 1 Jan 1970 was a Thursday; the first Monday was 5 Jan

function Calendar.day(now: number): number
	return math.floor(now / DAY)
end

function Calendar.week(now: number): number
	return math.floor((now - MONDAY_OFFSET) / WEEK)
end

function Calendar.secondsToNextDay(now: number): number
	return DAY - (now % DAY)
end

function Calendar.secondsToNextWeek(now: number): number
	return WEEK - ((now - MONDAY_OFFSET) % WEEK)
end

-- Season 1 started on Monday 14 December 2026 (week 2971), 00:00 UTC.
local FIRST_SEASON_WEEK = 2971
local FIRST_SEASON_DAY = (FIRST_SEASON_WEEK * WEEK + MONDAY_OFFSET) // DAY

-- Season pass seasons: a new one every Settings.SEASON.DAYS days.
function Calendar.season(now: number): number
	return math.max(1, (Calendar.day(now) - FIRST_SEASON_DAY) // Settings.SEASON.DAYS + 1)
end

function Calendar.secondsToNextSeason(now: number): number
	local daysIn = (Calendar.day(now) - FIRST_SEASON_DAY) % Settings.SEASON.DAYS
	return (Settings.SEASON.DAYS - daysIn - 1) * DAY + Calendar.secondsToNextDay(now)
end

-- Ranked seasons are longer, so ratings mean something: every Settings.RANKED.SEASON_WEEKS weeks.
function Calendar.rankedSeason(now: number): number
	return math.max(1, (Calendar.week(now) - FIRST_SEASON_WEEK) // Settings.RANKED.SEASON_WEEKS + 1)
end

function Calendar.secondsToNextRankedSeason(now: number): number
	local weeksIn = (Calendar.week(now) - FIRST_SEASON_WEEK) % Settings.RANKED.SEASON_WEEKS
	return (Settings.RANKED.SEASON_WEEKS - weeksIn - 1) * WEEK + Calendar.secondsToNextWeek(now)
end

--[[
	Themed weekly events. One runs every week, in this order, then repeats.
	  boosts   question kinds that come up more often (see QuestionBank.luau)
	  xp       XP multiplier for the week
	  goal     rounds to finish for the event's limited trophy (Catalog: event = id)
	To add one: copy an entry, add a title with the same event id to Catalog.luau.
]]
export type Event = {
	id: string,
	name: string,
	blurb: string,
	emoji: string,
	color: string,
	boosts: { [string]: number },
	xp: number,
	goal: number,
}

Calendar.EVENTS = {
	{
		id = "worldcup",
		name = "International Week",
		blurb = "Nations and World Cup winners all week.",
		emoji = "🌍",
		color = "#FFCD46",
		boosts = { worldCup = 4, nation = 2, nationPos = 2, nationAbroad = 2 },
		xp = 1.25,
		goal = 10,
	},
	{
		id = "derby",
		name = "Derby Day",
		blurb = "Club clues and career paths. Who crossed the divide?",
		emoji = "⚔️",
		color = "#FF5C7A",
		boosts = { twoClubs = 4, club = 2, clubNation = 2, clubDecade = 2, oneClub = 2 },
		xp = 1.25,
		goal = 10,
	},
	{
		id = "goldenboot",
		name = "Top Scorer Week",
		blurb = "Goals, caps and the numbers behind the legends.",
		emoji = "👟",
		color = "#FF963C",
		boosts = { intlOver = 3, intlUnder = 3, nationGoalsUnder = 3, capsOver = 3, nationCaps = 3, seasonGoals = 2 },
		xp = 1.25,
		goal = 10,
	},
	{
		id = "world",
		name = "Around the World",
		blurb = "Every clue is about a country.",
		emoji = "🧭",
		color = "#40F0BE",
		boosts = { nation = 4, nationPos = 3, clubNation = 3, country = 3, nationAbroad = 3, twoCountries = 2 },
		xp = 1.2,
		goal = 10,
	},
	{
		id = "legends",
		name = "Legends Week",
		blurb = "Ballon d'Or winners and the honours list.",
		emoji = "🌟",
		color = "#B48CFF",
		boosts = { ballonDor = 4, worldCup = 3, intlOver = 2, nationCaps = 2, decade = 3, nationEra = 3, oneClub = 2 },
		xp = 1.25,
		goal = 10,
	},
	{
		id = "positions",
		name = "Positions Week",
		blurb = "Defenders, midfielders, forwards. Know your roles.",
		emoji = "🧩",
		color = "#78C8FF",
		boosts = { nationPos = 4, clubPos = 4 },
		xp = 1.2,
		goal = 10,
	},
} :: { Event }

function Calendar.event(now: number): Event
	local events = Calendar.EVENTS
	return events[(Calendar.week(now) % #events) + 1]
end

-- A number that is the same for everyone today: the Daily 7 clues come from it.
function Calendar.dailySeed(now: number): number
	return (Calendar.day(now) * 7919) % 2147483646 + 1
end

return Calendar
