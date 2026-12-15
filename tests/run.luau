--[[
	Tests for the parts of Fillion that don't need Roblox Studio:
	the answer matcher, the player list and the question maker.

	Run from the repo folder:   luau tests/run.luau
	(`luau` is the Luau command-line tool: https://github.com/luau-lang/luau/releases)
]]

-- Roblox has a built-in Random class; the command-line tool does not.
-- This small stand-in is enough for the tests.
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

local AnswerMatcher = require("../src/server/Game/AnswerMatcher")
local QuestionBank = require("../src/server/Game/QuestionBank")
local PlayerData = require("../src/server/Data/Players")

local passed, failed = 0, 0
local function check(name: string, ok: boolean, detail: string?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. (if detail then ("  (" .. detail .. ")") else ""))
	end
end

local players = PlayerData.players
local entries = {}
local idByName: { [string]: number } = {}
for id, p in players do
	table.insert(entries, { id = id, name = p.name, aliases = p.aliases })
	idByName[p.name] = id
end
local index = AnswerMatcher.buildIndex(entries)

-- normalize ---------------------------------------------------------------
check("normalize accents", AnswerMatcher.normalize("Kylian Mbappé") == "kylian mbappe")
check("normalize upper accents", AnswerMatcher.normalize("ÉDEN HÄZARD") == "eden hazard")
check("normalize ø", AnswerMatcher.normalize("Martin Ødegaard") == "martin odegaard")
check("normalize apostrophe", AnswerMatcher.normalize("N'Golo Kanté") == "ngolo kante")
check("normalize hyphen + spaces", AnswerMatcher.normalize("  Trent   Alexander-Arnold ") == "trent alexander arnold")
check("normalize İ", AnswerMatcher.normalize("İlkay Gündoğan") == "ilkay gundogan")

-- edit distance -------------------------------------------------------------
check("distance same", AnswerMatcher.editDistance("rooney", "rooney", 2) == 0)
check("distance swap", AnswerMatcher.editDistance("roonye", "rooney", 2) == 1)
check("distance cap", AnswerMatcher.editDistance("abc", "xyzxyz", 1) == 2)

-- matching ------------------------------------------------------------------
local function one(typed: string): string?
	local ids = AnswerMatcher.candidates(index, typed)
	if #ids == 1 then
		return players[ids[1]].name
	end
	return nil
end

check("full name", one("wayne rooney") == "Wayne Rooney")
check("surname", one("Haaland") == "Erling Haaland")
check("accent-free", one("mbappe") == "Kylian Mbappé")
check("typo", one("lewandoski") == "Robert Lewandowski")
check("typo2", one("ibrahimovic") == "Zlatan Ibrahimović")
check("no spaces", one("alexanderarnold") == "Trent Alexander-Arnold")
check("split apostrophe", one("n golo kante") == "N'Golo Kanté")
check("alias", one("cr7") == "Cristiano Ronaldo")
check("van surname", one("van dijk") == "Virgil van Dijk")
check("short no typo", one("pepe") == "Pepe" and one("pele") == "Pelé")
check("short not fuzzy", #AnswerMatcher.candidates(index, "kant") == 0)
check("gibberish", #AnswerMatcher.candidates(index, "asdfghjk") == 0)
check("too short", #AnswerMatcher.candidates(index, "a") == 0)

-- judging -------------------------------------------------------------------
local realMadrid = {}
local arsenal = {}
for id, p in players do
	if table.find(p.clubs, "Real Madrid") then
		realMadrid[id] = true
	end
	if table.find(p.clubs, "Arsenal") then
		arsenal[id] = true
	end
end

local v, id = AnswerMatcher.judge(index, "henry", arsenal, {}, nil)
check("judge correct", v == "correct" and id == idByName["Thierry Henry"])

v = AnswerMatcher.judge(index, "Henry", arsenal, { [idByName["Thierry Henry"]] = true }, nil)
check("judge repeat", v == "repeat", v)

v = AnswerMatcher.judge(index, "henry", arsenal, {}, { [idByName["Thierry Henry"]] = "Sam" })
check("judge taken", v == "taken", v)

v, id = AnswerMatcher.judge(index, "Gerrard", arsenal, {}, nil)
check("judge wrong", v == "wrong" and id == idByName["Steven Gerrard"], v)

v = AnswerMatcher.judge(index, "Notaplayer Atall", arsenal, {}, nil)
check("judge unknown", v == "unknown", v)

-- "Ronaldo" fits both Ronaldos on a Real Madrid question.
v = AnswerMatcher.judge(index, "ronaldo", realMadrid, {}, nil)
check("judge ambiguous", v == "ambiguous", v)
-- ...but once one is used, it means the other one.
v, id = AnswerMatcher.judge(index, "ronaldo", realMadrid, { [idByName["Cristiano Ronaldo"]] = true }, nil)
check("judge ambiguous resolves", v == "correct" and id == idByName["Ronaldo Nazário"], v)
-- On an Al Nassr question only one Ronaldo fits.
local alNassr = { [idByName["Cristiano Ronaldo"]] = true }
v, id = AnswerMatcher.judge(index, "Ronaldo", alNassr, {}, nil)
check("judge picks the fitting one", v == "correct" and id == idByName["Cristiano Ronaldo"], v)

-- data sanity ---------------------------------------------------------------
local positions = { GK = true, DEF = true, MID = true, FWD = true }
local seenNames: { [string]: boolean } = {}
for _, p in players do
	check("unique name " .. p.name, not seenNames[p.name])
	seenNames[p.name] = true
	check("position " .. p.name, positions[p.pos] == true, p.pos)
	check("clubs " .. p.name, #p.clubs > 0)
	if p.intl then
		check("intl " .. p.name, p.intl.caps > 0 and p.intl.goals >= 0 and p.intl.goals <= p.intl.caps)
	end
	-- every player must be findable by their full name
	local ids = AnswerMatcher.candidates(index, p.name)
	check("findable " .. p.name, #ids == 1 and players[ids[1]].name == p.name)
end

-- questions -----------------------------------------------------------------
local bank = QuestionBank.build(players)
check("enough clubs", #bank.clubs >= 10, tostring(#bank.clubs))
check("enough nations", #bank.nations >= 6, tostring(#bank.nations))

for seed = 1, 200 do
	local rng = Random.new(seed)
	local round = QuestionBank.makeRound(bank, 7, rng)
	check("round has 7 (seed " .. seed .. ")", #round == 7, tostring(#round))
	local keys = {}
	for _, q in round do
		check("no repeat question", not keys[q.key], q.key)
		keys[q.key] = true
		check("question has answers: " .. q.prompt, q.count >= 3, tostring(q.count))
	end
end

print(("\n%d passed, %d failed"):format(passed, failed))
print(("%d players, %d clubs and %d nations big enough for questions"):format(#players, #bank.clubs, #bank.nations))
if failed > 0 then
	error("tests failed")
end
