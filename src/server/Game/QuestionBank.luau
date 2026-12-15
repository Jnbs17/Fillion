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
}

export type Question = {
	kind: string,
	key: string, -- unique per question, used to avoid repeats in a round
	prompt: string,
	valid: { [number]: boolean },
	count: number,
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
local MIN_CLUB = 6
local MIN_NATION = 6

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
	}
	for id, p in players do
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
		if #ids >= MIN_CLUB then
			table.insert(bank.clubs, club)
		end
	end
	for nation, ids in bank.byNation do
		if #ids >= MIN_NATION then
			table.insert(bank.nations, nation)
		end
	end
	-- Sorted so the same seed always gives the same questions (tests rely on it).
	table.sort(bank.clubs)
	table.sort(bank.nations)
	return bank
end

local function make(kind: string, key: string, prompt: string, ids: { number }, minimum: number?): Question?
	if #ids < (minimum or QuestionBank.MIN_ANSWERS) then
		return nil
	end
	local valid, count = toSet(ids)
	return { kind = kind, key = key, prompt = prompt, valid = valid, count = count }
end

type Builder = (Bank, Random) -> Question?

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
			local pos = pick({ "DEF", "MID", "FWD" }, rng)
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
			return make(
				"intlUnder",
				`iu:{limit}`,
				`Name a retired international with fewer than {limit} goals for their country`,
				ids
			)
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
			return make(
				"intlOver",
				`io:{limit}`,
				`Name a retired international with more than {limit} goals for their country`,
				ids
			)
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
			return make(
				"nationGoalsUnder",
				`ngu:{nation}:{limit}`,
				`Name a retired {nation} international with fewer than {limit} goals for {the(nation)}`,
				ids,
				3
			)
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
			return make(
				"capsOver",
				`co:{limit}`,
				`Name a retired international with more than {limit} caps`,
				ids
			)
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
	-- Name a goalkeeper who has played for Chelsea / a defender ...
	{
		kind = "clubPos",
		weight = 1,
		build = function(bank, rng)
			local club = pick(bank.clubs, rng)
			local pos = pick({ "DEF", "MID", "FWD" }, rng)
			local ids = filter(bank.byClub[club], bank.players, function(p)
				return p.pos == pos
			end)
			return make("clubPos", `cp:{club}:{pos}`, `Name a {POSITION_WORD[pos]} who has played for {club}`, ids, 3)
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
}

function QuestionBank.categoryOf(kind: string): string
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
