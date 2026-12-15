--!strict
--[[
	QuestionBank: makes the clues from the player list.

	Every question is checked against the list before it is used, so a
	question always has at least a few right answers. No Roblox-only code
	here, so it can be tested outside Studio.

	To add a new kind of question, add a function to BUILDERS below. It gets
	the indexes and a Random, and returns a Question or nil.
]]

local QuestionBank = {}

-- Hand-made clues (CustomClues.luau) and this season's snapshot details.
local CustomClues = if script then require(script.Parent.Parent.Data.CustomClues) else require("../Data/CustomClues")
local SeasonStats = if script then require(script.Parent.Parent.Data.SeasonStats) else require("../Data/SeasonStats")
local SeasonRatings = if script then require(script.Parent.Parent.Data.SeasonRatings) else require("../Data/SeasonRatings")

type PlayerRecord = {
	name: string,
	aliases: { string }?,
	nation: string,
	pos: string,
	clubs: { string },
	intl: { caps: number, goals: number }?,
	ballonDor: { number }?,
	worldCup: { number }?,
	fame: number?,
	born: number?,
	countries: { string }?,
	season: { goals: number?, cleanSheets: number?, rating: number? }?,
}

export type Question = {
	kind: string,
	key: string, -- unique per question, used to avoid repeats in a round
	prompt: string,
	valid: { [number]: boolean },
	count: number,
	-- Players we can't judge for this clue (e.g. no caps/goals on record):
	-- naming one gets "try someone else", never a wrong answer.
	unsure: { [number]: boolean }?,
}

export type Bank = {
	players: { PlayerRecord },
	byClub: { [string]: { number } },
	byNation: { [string]: { number } },
	clubs: { string }, -- clubs with enough players for a question
	nations: { string }, -- nations with enough players for a question
	withIntl: { number },
	ballonDor: { number },
	worldCup: { number },
	byCountry: { [string]: { number } }, -- played club football in this country
	countries: { string }, -- countries with enough players for a question
	withBorn: { number },
	decades: { number }, -- birth decades with enough players, e.g. 1980
	oneClub: { number },
	withSeason: { number },
	custom: { { prompt: string, category: string, ids: { number } } },
	unknownCustom: { string }, -- names in CustomClues.luau that match no player
}

local POSITION_WORD = {
	GK = "goalkeeper",
	DEF = "defender",
	MID = "midfielder",
	FWD = "forward",
}

-- "from Netherlands" reads badly; these countries take "the".
local NEEDS_THE = {
	["Netherlands"] = true,
	["United States"] = true,
	["Republic of Ireland"] = true,
	["Czech Republic"] = true,
	["Ivory Coast"] = true,
}
local function the(nation: string): string
	return if NEEDS_THE[nation] then "the " .. nation else nation
end

QuestionBank.MIN_ANSWERS = 4 -- a question needs at least this many right answers
-- A club or nation is only asked about when at least this many of its
-- players are reasonably well known (fame 1-3). With over a thousand players
-- in the list, this keeps out clubs only a few fans would know.
local MIN_CLUB = 6
local MIN_NATION = 6
local MIN_COUNTRY = 10
local KNOWN_FAME = 3

local function known(p: PlayerRecord): boolean
	return (p.fame or 3) <= KNOWN_FAME
end

local function countKnown(ids: { number }, players: { PlayerRecord }): number
	local n = 0
	for _, id in ids do
		if known(players[id]) then
			n += 1
		end
	end
	return n
end

local function toSet(ids: { number }): ({ [number]: boolean }, number)
	local set = {}
	for _, id in ids do
		set[id] = true
	end
	return set, #ids
end

local function filter(ids: { number }, players: { PlayerRecord }, keep: (PlayerRecord) -> boolean): { number }
	local out = {}
	for _, id in ids do
		if keep(players[id]) then
			table.insert(out, id)
		end
	end
	return out
end

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

function QuestionBank.build(players: { PlayerRecord }): Bank
	local bank: Bank = {
		players = players,
		byClub = {},
		byNation = {},
		clubs = {},
		nations = {},
		withIntl = {},
		ballonDor = {},
		worldCup = {},
		byCountry = {},
		countries = {},
		withBorn = {},
		decades = {},
		oneClub = {},
		withSeason = {},
		custom = {},
		unknownCustom = {},
	}
	local byName: { [string]: number } = {}
	local byDecade: { [number]: number } = {}
	for id, p in players do
		byName[p.name] = id
		for _, country in p.countries or {} do
			bank.byCountry[country] = bank.byCountry[country] or {}
			table.insert(bank.byCountry[country], id)
		end
		if p.born then
			table.insert(bank.withBorn, id)
			local decade = p.born // 10 * 10
			if known(p) then
				byDecade[decade] = (byDecade[decade] or 0) + 1
			end
			-- Only players old enough to have finished their career.
			if #p.clubs == 1 and p.born <= 1982 then
				table.insert(bank.oneClub, id)
			end
		end
		if p.season then
			table.insert(bank.withSeason, id)
		end
		for _, club in p.clubs do
			bank.byClub[club] = bank.byClub[club] or {}
			if not table.find(bank.byClub[club], id) then
				table.insert(bank.byClub[club], id)
			end
		end
		bank.byNation[p.nation] = bank.byNation[p.nation] or {}
		table.insert(bank.byNation[p.nation], id)
		if p.intl then
			table.insert(bank.withIntl, id)
		end
		if p.ballonDor and #p.ballonDor > 0 then
			table.insert(bank.ballonDor, id)
		end
		if p.worldCup and #p.worldCup > 0 then
			table.insert(bank.worldCup, id)
		end
	end
	for club, ids in bank.byClub do
		if countKnown(ids, players) >= MIN_CLUB then
			table.insert(bank.clubs, club)
		end
	end
	for nation, ids in bank.byNation do
		if countKnown(ids, players) >= MIN_NATION then
			table.insert(bank.nations, nation)
		end
	end
	for country, ids in bank.byCountry do
		if countKnown(ids, players) >= MIN_COUNTRY then
			table.insert(bank.countries, country)
		end
	end
	for decade, n in byDecade do
		if n >= MIN_NATION then
			table.insert(bank.decades, decade)
		end
	end
	for _, clue in CustomClues.clues do
		local ids = {}
		for _, name in clue.answers do
			local id = byName[name]
			if id then
				table.insert(ids, id)
			else
				table.insert(bank.unknownCustom, `{clue.prompt}: {name}`)
			end
		end
		table.insert(bank.custom, { prompt = clue.prompt, category = clue.category or "FOOTBALL", ids = ids })
	end
	-- Sorted so the same seed always gives the same questions (tests rely on it).
	table.sort(bank.clubs)
	table.sort(bank.nations)
	table.sort(bank.countries)
	table.sort(bank.decades)
	return bank
end

local function make(kind: string, key: string, prompt: string, ids: { number }, minimum: number?): Question?
	if #ids < (minimum or QuestionBank.MIN_ANSWERS) then
		return nil
	end
	local valid, count = toSet(ids)
	return { kind = kind, key = key, prompt = prompt, valid = valid, count = count }
end

-- For stat clues: everyone in `pool` without caps/goals on record is unsure.
local function withoutStats(q: Question?, bank: Bank, pool: { number }?): Question?
	if q then
		local unsure: { [number]: boolean } = {}
		if pool then
			for _, id in pool do
				if bank.players[id].intl == nil then
					unsure[id] = true
				end
			end
		else
			for id, p in bank.players do
				if p.intl == nil then
					unsure[id] = true
				end
			end
		end
		q.unsure = unsure
	end
	return q
end

type Builder = (Bank, Random) -> Question?

-- A limit for a "this season" clue, from `options`, never below the number
-- the snapshot is complete from (below it, some right answers are missing).
local function seasonLimit(rng: Random, options: { number }, completeFrom: number?): number?
	if completeFrom == nil then
		return nil
	end
	local ok: { number } = {}
	for _, n in options do
		if n >= completeFrom then
			table.insert(ok, n)
		end
	end
	return if #ok > 0 then pick(ok, rng) else nil
end

local BUILDERS: { { kind: string, weight: number, build: Builder } } = {
	-- Name a player who has played for Arsenal
	{
		kind = "club",
		weight = 5,
		build = function(bank, rng)
			local club = pick(bank.clubs, rng)
			return make("club", "club:" .. club, `Name a player who has played for {club}`, bank.byClub[club])
		end,
	},
	-- Name a player from Brazil
	{
		kind = "nation",
		weight = 3,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			return make("nation", "nation:" .. nation, `Name a player from {the(nation)}`, bank.byNation[nation])
		end,
	},
	-- Name a midfielder from Spain
	{
		kind = "nationPos",
		weight = 2,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			local pos = pick({ "GK", "DEF", "DEF", "MID", "MID", "FWD", "FWD" }, rng)
			local ids = filter(bank.byNation[nation], bank.players, function(p)
				return p.pos == pos
			end)
			return make("nationPos", `np:{nation}:{pos}`, `Name a {POSITION_WORD[pos]} from {the(nation)}`, ids, 3)
		end,
	},
	-- Name a player from France who has played for Arsenal
	{
		kind = "clubNation",
		weight = 2,
		build = function(bank, rng)
			local club = pick(bank.clubs, rng)
			local nation = pick(bank.nations, rng)
			local ids = filter(bank.byClub[club], bank.players, function(p)
				return p.nation == nation
			end)
			return make("clubNation", `cn:{club}:{nation}`, `Name a player from {the(nation)} who has played for {club}`, ids, 3)
		end,
	},
	-- Name a player who has played for both Chelsea and Real Madrid
	{
		kind = "twoClubs",
		weight = 3,
		build = function(bank, rng)
			local a = pick(bank.clubs, rng)
			local b = pick(bank.clubs, rng)
			if a == b then
				return nil
			end
			if a > b then
				a, b = b, a
			end
			local ids = filter(bank.byClub[a], bank.players, function(p)
				return table.find(p.clubs, b) ~= nil
			end)
			return make("twoClubs", `cc:{a}:{b}`, `Name a player who has played for both {a} and {b}`, ids, 3)
		end,
	},
	-- "Retired international" = their national-team career is over, so the
	-- numbers can no longer change.
	-- Name a retired international with fewer than 10 goals for their country
	{
		kind = "intlUnder",
		weight = 2,
		build = function(bank, rng)
			local limit = pick({ 5, 10, 15 }, rng)
			local ids = filter(bank.withIntl, bank.players, function(p)
				return (p.intl :: any).goals < limit
			end)
			return withoutStats(make(
				"intlUnder",
				`iu:{limit}`,
				`Name a retired international with fewer than {limit} goals for their country`,
				ids
			), bank, nil)
		end,
	},
	-- Name a player who scored more than 40 goals for their country
	{
		kind = "intlOver",
		weight = 2,
		build = function(bank, rng)
			local limit = pick({ 30, 40, 50 }, rng)
			local ids = filter(bank.withIntl, bank.players, function(p)
				return (p.intl :: any).goals > limit
			end)
			return withoutStats(make(
				"intlOver",
				`io:{limit}`,
				`Name a retired international with more than {limit} goals for their country`,
				ids
			), bank, nil)
		end,
	},
	-- Name a player from England who scored fewer than 10 goals for England
	{
		kind = "nationGoalsUnder",
		weight = 2,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			local limit = pick({ 10, 20, 30 }, rng)
			local ids = filter(bank.byNation[nation], bank.players, function(p)
				return p.intl ~= nil and p.intl.goals < limit
			end)
			return withoutStats(make(
				"nationGoalsUnder",
				`ngu:{nation}:{limit}`,
				`Name a retired {nation} international with fewer than {limit} goals for {the(nation)}`,
				ids,
				3
			), bank, bank.byNation[nation])
		end,
	},
	-- Name a player with more than 100 caps
	{
		kind = "capsOver",
		weight = 1,
		build = function(bank, rng)
			local limit = pick({ 100, 120 }, rng)
			local ids = filter(bank.withIntl, bank.players, function(p)
				return (p.intl :: any).caps > limit
			end)
			return withoutStats(make(
				"capsOver",
				`co:{limit}`,
				`Name a retired international with more than {limit} caps`,
				ids
			), bank, nil)
		end,
	},
	-- Name a Ballon d'Or winner
	{
		kind = "ballonDor",
		weight = 1,
		build = function(bank, _rng)
			return make("ballonDor", "bdo", "Name a Ballon d'Or winner", bank.ballonDor)
		end,
	},
	-- Name a World Cup winner
	{
		kind = "worldCup",
		weight = 1,
		build = function(bank, _rng)
			return make("worldCup", "wc", "Name a player who won the World Cup (up to 2022)", bank.worldCup)
		end,
	},
	-- Name a goalkeeper who has played for Chelsea / a defender ... (below)
	{
		kind = "clubPos",
		weight = 1,
		build = function(bank, rng)
			local club = pick(bank.clubs, rng)
			local pos = pick({ "GK", "DEF", "DEF", "MID", "MID", "FWD", "FWD" }, rng)
			local ids = filter(bank.byClub[club], bank.players, function(p)
				return p.pos == pos
			end)
			return make("clubPos", `cp:{club}:{pos}`, `Name a {POSITION_WORD[pos]} who has played for {club}`, ids, 3)
		end,
	},

	-- LEAGUES ---------------------------------------------------------------
	-- Name a player who has played club football in Italy
	{
		kind = "country",
		weight = 3,
		build = function(bank, rng)
			local country = pick(bank.countries, rng)
			return make("country", "ct:" .. country, `Name a player who has played club football in {the(country)}`, bank.byCountry[country])
		end,
	},
	-- Name a player from Brazil who has played club football in England
	{
		kind = "nationAbroad",
		weight = 3,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			local country = pick(bank.countries, rng)
			if nation == country then
				return nil
			end
			local ids = filter(bank.byNation[nation], bank.players, function(p)
				return p.countries ~= nil and table.find(p.countries, country) ~= nil
			end)
			return make(
				"nationAbroad",
				`na:{nation}:{country}`,
				`Name a player from {the(nation)} who has played club football in {the(country)}`,
				ids,
				3
			)
		end,
	},
	-- Name a player who has played club football in both Spain and Italy
	{
		kind = "twoCountries",
		weight = 2,
		build = function(bank, rng)
			local a = pick(bank.countries, rng)
			local b = pick(bank.countries, rng)
			if a == b then
				return nil
			end
			if a > b then
				a, b = b, a
			end
			local ids = filter(bank.byCountry[a], bank.players, function(p)
				return table.find(p.countries :: { string }, b) ~= nil
			end)
			return make("twoCountries", `tc:{a}:{b}`, `Name a player who has played club football in both {the(a)} and {the(b)}`, ids)
		end,
	},

	-- ERAS ------------------------------------------------------------------
	-- Name a player born in the 1970s
	{
		kind = "decade",
		weight = 1,
		build = function(bank, rng)
			local decade = pick(bank.decades, rng)
			local ids = filter(bank.withBorn, bank.players, function(p)
				return (p.born :: number) // 10 * 10 == decade
			end)
			return make("decade", `d:{decade}`, `Name a player born in the {decade}s`, ids)
		end,
	},
	-- Name a player born in the 1980s who has played for Arsenal
	{
		kind = "clubDecade",
		weight = 3,
		build = function(bank, rng)
			local club = pick(bank.clubs, rng)
			local decade = pick(bank.decades, rng)
			local ids = filter(bank.byClub[club], bank.players, function(p)
				return p.born ~= nil and p.born // 10 * 10 == decade
			end)
			return make("clubDecade", `cd:{club}:{decade}`, `Name a player born in the {decade}s who has played for {club}`, ids, 3)
		end,
	},
	-- Name a player from Italy born before 1970
	{
		kind = "nationEra",
		weight = 2,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			local before = rng:NextNumber() < 0.5
			local year = if before then pick({ 1960, 1970, 1980 }, rng) else pick({ 1990, 1995, 2000 }, rng)
			local ids = filter(bank.byNation[nation], bank.players, function(p)
				return p.born ~= nil and (if before then p.born < year else p.born >= year)
			end)
			local when = if before then `before {year}` else `in {year} or later`
			return make("nationEra", `ne:{nation}:{when}`, `Name a player from {the(nation)} born {when}`, ids, 3)
		end,
	},
	-- Name a player who only ever played for one club
	{
		kind = "oneClub",
		weight = 1,
		build = function(bank, _rng)
			return make("oneClub", "oc", "Name a one-club player: a whole career at one club", bank.oneClub)
		end,
	},
	-- Name a retired Brazil international with more than 50 caps
	{
		kind = "nationCaps",
		weight = 1,
		build = function(bank, rng)
			local nation = pick(bank.nations, rng)
			local limit = pick({ 50, 75, 100 }, rng)
			local ids = filter(bank.byNation[nation], bank.players, function(p)
				return p.intl ~= nil and p.intl.caps > limit
			end)
			return withoutStats(make(
				"nationCaps",
				`nc:{nation}:{limit}`,
				`Name a retired {nation} international with more than {limit} caps`,
				ids,
				3
			), bank, bank.byNation[nation])
		end,
	},

	-- THIS SEASON (a dated snapshot, see SeasonStats.luau) ----------------------
	-- Name a player with 8+ Premier League goals this season (as of 14 Dec)
	{
		kind = "seasonGoals",
		weight = 2,
		build = function(bank, rng)
			local limit = seasonLimit(rng, { 6, 7, 8, 10, 12 }, SeasonStats.completeFrom.goals)
			if not limit then
				return nil
			end
			local ids = filter(bank.withSeason, bank.players, function(p)
				return ((p.season :: any).goals or 0) >= limit
			end)
			return make(
				"seasonGoals",
				`sg:{limit}`,
				`Name a player with {limit}+ {SeasonStats.label} goals this season (as of {SeasonStats.asOf})`,
				ids,
				3
			)
		end,
	},
	-- Name a goalkeeper with 5+ Premier League clean sheets this season
	{
		kind = "seasonCleanSheets",
		weight = 1,
		build = function(bank, rng)
			local limit = seasonLimit(rng, { 4, 5, 6, 7 }, SeasonStats.completeFrom.cleanSheets)
			if not limit then
				return nil
			end
			local ids = filter(bank.withSeason, bank.players, function(p)
				return ((p.season :: any).cleanSheets or 0) >= limit
			end)
			return make(
				"seasonCleanSheets",
				`scs:{limit}`,
				`Name a goalkeeper with {limit}+ {SeasonStats.label} clean sheets this season (as of {SeasonStats.asOf})`,
				ids,
				3
			)
		end,
	},
	-- Name a player with an average rating of 7.4+ this season
	{
		kind = "seasonRating",
		weight = 2,
		build = function(bank, rng)
			if not SeasonRatings.useRatings then
				return nil
			end
			local limit = seasonLimit(rng, { 7.3, 7.4, 7.5 }, SeasonRatings.completeFrom)
			if not limit then
				return nil
			end
			local ids = filter(bank.withSeason, bank.players, function(p)
				return ((p.season :: any).rating or 0) >= limit
			end)
			return make(
				"seasonRating",
				`sr:{limit}`,
				`Name a player with an average {SeasonRatings.label} rating of {string.format("%.1f", limit)}+ this season (as of {SeasonRatings.asOf})`,
				ids
			)
		end,
	},

	-- CUSTOM: hand-made clues from CustomClues.luau --------------------------
	{
		kind = "custom",
		weight = 3,
		build = function(bank, rng)
			if #bank.custom == 0 then
				return nil
			end
			local clue = pick(bank.custom, rng)
			return make("custom:" .. clue.category, "cu:" .. clue.prompt, clue.prompt, clue.ids)
		end,
	},
}

-- Short label shown above each clue.
local CATEGORY: { [string]: string } = {
	club = "CLUBS",
	nation = "NATIONS",
	nationPos = "POSITIONS",
	clubNation = "CLUBS",
	twoClubs = "CAREER PATHS",
	intlUnder = "STATS",
	intlOver = "STATS",
	nationGoalsUnder = "STATS",
	capsOver = "STATS",
	ballonDor = "HONOURS",
	worldCup = "HONOURS",
	clubPos = "POSITIONS",
	country = "LEAGUES",
	nationAbroad = "LEAGUES",
	twoCountries = "LEAGUES",
	decade = "ERAS",
	clubDecade = "ERAS",
	nationEra = "ERAS",
	oneClub = "CAREER PATHS",
	nationCaps = "STATS",
	seasonGoals = "THIS SEASON",
	seasonCleanSheets = "THIS SEASON",
	seasonRating = "THIS SEASON",
}

function QuestionBank.categoryOf(kind: string): string
	-- Custom clues carry their own label: "custom:HONOURS".
	local custom = string.match(kind, "^custom:(.+)$")
	if custom then
		return custom
	end
	return CATEGORY[kind] or "FOOTBALL"
end

-- `boosts` (optional) multiplies the weight of some kinds, for themed weeks:
-- { worldCup = 4 } makes World Cup clues four times as likely.
export type Boosts = { [string]: number }

local function weightOf(b: { kind: string, weight: number }, boosts: Boosts?): number
	return b.weight * (if boosts and boosts[b.kind] then boosts[b.kind] else 1)
end

local function pickBuilder(rng: Random, boosts: Boosts?): Builder
	local total = 0
	for _, b in BUILDERS do
		total += weightOf(b, boosts)
	end
	local roll = rng:NextNumber() * total
	for _, b in BUILDERS do
		roll -= weightOf(b, boosts)
		if roll <= 0 then
			return b.build
		end
	end
	return BUILDERS[1].build
end

--[[
	Make `count` different questions. Kinds are spread out so a round is not
	seven club questions in a row. Keys in `avoid` are never used (for a skip).
]]
function QuestionBank.makeRound(bank: Bank, count: number, rng: Random, boosts: Boosts?, avoid: { [string]: boolean }?): { Question }
	local round: { Question } = {}
	local usedKeys: { [string]: boolean } = table.clone(avoid or {})
	local kindCount: { [string]: number } = {}
	local attempts = 0
	while #round < count and attempts < 2000 do
		attempts += 1
		local q = pickBuilder(rng, boosts)(bank, rng)
		if q and not usedKeys[q.key] and (kindCount[q.kind] or 0) < 2 then
			usedKeys[q.key] = true
			kindCount[q.kind] = (kindCount[q.kind] or 0) + 1
			table.insert(round, q)
		end
	end
	return round
end

-- A hint for a clue: the position, nation and first letter of one right answer.
-- e.g. "A midfielder from Spain, surname starts with X"
function QuestionBank.hint(bank: Bank, q: Question, rng: Random): string
	local pool: { number } = {}
	for id in q.valid do
		table.insert(pool, id)
	end
	table.sort(pool)
	if #pool == 0 then
		return "No hint for this one, sorry!"
	end
	local p = bank.players[pool[rng:NextInteger(1, #pool)]]
	local words = string.split(p.name, " ")
	local surname = words[#words]
	local first = string.sub(surname, 1, (utf8.offset(surname, 2) or 2) - 1)
	local position = POSITION_WORD[p.pos] or "player"
	local article = if string.find(position, "^[aeiou]") then "An" else "A"
	return `{article} {position} from {the(p.nation)}, surname starts with "{string.upper(first)}"`
end

-- A few right answers nobody gave, to show when time runs out.
function QuestionBank.examples(bank: Bank, q: Question, exclude: { [number]: boolean }, max: number, rng: Random): { string }
	local pool: { number } = {}
	for id in q.valid do
		if not exclude[id] then
			table.insert(pool, id)
		end
	end
	table.sort(pool)
	local out: { string } = {}
	while #out < max and #pool > 0 do
		local i = rng:NextInteger(1, #pool)
		table.insert(out, bank.players[pool[i]].name)
		table.remove(pool, i)
	end
	return out
end

return QuestionBank
