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
local Rarity = require("../src/server/Game/Rarity")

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
-- Surnames shared by several players resolve by who fits the question.
local function fits(typed: string, expected: string): boolean
	local valid = { [idByName[expected]] = true }
	local verdict, id = AnswerMatcher.identify(index, typed, valid)
	return verdict == "match" and id == idByName[expected]
end
check("surname", fits("Haaland", "Erling Haaland"))
check("accent-free", fits("mbappe", "Kylian Mbappé"))
check("typo", one("lewandoski") == "Robert Lewandowski")
check("typo2", fits("ibrahimovic", "Zlatan Ibrahimović"))
check("no spaces", one("alexanderarnold") == "Trent Alexander-Arnold")
check("split apostrophe", one("n golo kante") == "N'Golo Kanté")
check("alias", one("cr7") == "Cristiano Ronaldo")
check("van surname", one("van dijk") == "Virgil van Dijk")
-- "Pepe" and "Pelé" are also surnames (Nicolas Pépé, Abedi Pele): typing the
-- whole name still means the one-name player.
local _, pepeId = AnswerMatcher.identify(index, "pepe", {})
local _, peleId = AnswerMatcher.identify(index, "pele", {})
check("short no typo", pepeId == idByName["Pepe"] and peleId == idByName["Pelé"])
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

local function name(id: number?): string?
	return if id then players[id].name else nil
end

local v, id = AnswerMatcher.identify(index, "henry", arsenal)
check("identify right", v == "match" and arsenal[id :: number] == true and name(id) == "Thierry Henry")

v, id = AnswerMatcher.identify(index, "Gerrard", arsenal)
check("identify wrong", v == "match" and not arsenal[id :: number] and name(id) == "Steven Gerrard", v)

v = AnswerMatcher.identify(index, "Notaplayer Atall", arsenal)
check("identify unknown", v == "unknown", v)

-- "Ronaldo" fits both Ronaldos on a Real Madrid question: ask for more.
v = AnswerMatcher.identify(index, "ronaldo", realMadrid)
check("identify ambiguous", v == "ambiguous", v)
-- On an Al Nassr question only one Ronaldo fits.
local alNassr = { [idByName["Cristiano Ronaldo"]] = true }
v, id = AnswerMatcher.identify(index, "Ronaldo", alNassr)
check("identify picks the fitting one", v == "match" and name(id) == "Cristiano Ronaldo", v)
-- Several players, none fit: still ambiguous rather than guessing.
v = AnswerMatcher.identify(index, "silva", arsenal)
check("identify ambiguous none fit", v == "ambiguous", v)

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
	local verdict, found = AnswerMatcher.identify(index, p.name, {})
	check("findable " .. p.name, verdict == "match" and found ~= nil and players[found].name == p.name, verdict)
end

-- clubs: every club has a country, and no club is spelled two ways -------------
local clubCountries = PlayerData.clubCountries
local foldedClub: { [string]: string } = {}
for _, p in players do
	for _, club in p.clubs do
		check("club has a country: " .. club .. " (" .. p.name .. ")", clubCountries[club] ~= nil)
	end
	if p.born then
		check("born " .. p.name, p.born >= 1930 and p.born <= 2012, tostring(p.born))
	end
end
for club in clubCountries do
	local key = AnswerMatcher.normalize(club):gsub(" ", "")
	check("club spelled one way: " .. club .. " / " .. (foldedClub[key] or ""), foldedClub[key] == nil)
	foldedClub[key] = club
end
check("hand-written players kept", PlayerData.handCount >= 160, tostring(PlayerData.handCount))
check("big player list", #players >= 1000, tostring(#players))
for _, name in PlayerData.unknownSeasonNames do
	print("note: season stats name matches no player: " .. name)
end

-- rarity ----------------------------------------------------------------------
local function fameOf(id: number): number
	return players[id].fame or 3
end
for _, p in players do
	check("fame set " .. p.name, p.fame ~= nil and p.fame >= 1 and p.fame <= 5)
end
local argentina = {}
for id, p in players do
	if p.nation == "Argentina" then
		argentina[id] = true
	end
end
local function tierFor(name: string, valid, same: number, correct: number, online: boolean): number
	local id = idByName[name]
	return Rarity.tier(Rarity.score(fameOf(id), Rarity.relative(fameOf, valid, id), same, correct, online), 7)
end
local messiTier = tierFor("Lionel Messi", argentina, 1, 1, false)
local mascheranoTier = tierFor("Javier Mascherano", argentina, 1, 1, false)
check("Messi is the common answer for Argentina", messiTier == 1, tostring(messiTier))
check("Mascherano is rarer than Messi", mascheranoTier > messiTier, tostring(mascheranoTier))
local englandMid = {}
for id, p in players do
	if p.nation == "England" and p.pos == "MID" then
		englandMid[id] = true
	end
end
check("Gareth Barry is a top-tier deep cut", tierFor("Gareth Barry", englandMid, 1, 1, false) >= 6)
check("sharing an answer lowers its tier", tierFor("Javier Mascherano", argentina, 3, 3, true) < mascheranoTier)
check("unique answer online never lowers tier", tierFor("Javier Mascherano", argentina, 1, 3, true) >= mascheranoTier)
for n = 0, 10 do
	local t = Rarity.tier(n / 10, 7)
	check("tier in range", t >= 1 and t <= 7)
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

-- new clue kinds: each can be made, and every answer really fits ---------------
for _, line in bank.unknownCustom do
	check("custom clue answer is a known player: " .. line, false)
end
check("countries for questions", #bank.countries >= 6, tostring(#bank.countries))
check("decades for questions", #bank.decades >= 4, tostring(#bank.decades))
local KINDS = {
	"country", "nationAbroad", "twoCountries", "decade", "clubDecade", "nationEra", "oneClub",
	"nationCaps", "seasonGoals", "seasonCleanSheets", "custom",
}
for _, kind in KINDS do
	local made = 0
	for seed = 1, 40 do
		local round = QuestionBank.makeRound(bank, 7, Random.new(seed), { [kind] = 1000 })
		for _, q in round do
			local base = string.match(q.kind, "^[^:]+")
			if base == kind then
				made += 1
				check(kind .. " has answers: " .. q.prompt, q.count >= 3, tostring(q.count))
			end
		end
	end
	check("clue kind can be made: " .. kind, made > 0)
end
-- Spot checks that answers mean what the words say.
local function validFor(prompt: string): { [number]: boolean }?
	for seed = 1, 400 do
		for _, q in QuestionBank.makeRound(bank, 7, Random.new(seed), { country = 50, twoCountries = 50 }) do
			if q.prompt == prompt then
				return q.valid
			end
		end
	end
	return nil
end
local inItaly = validFor("Name a player who has played club football in Italy")
check("Italy clue found", inItaly ~= nil)
if inItaly then
	check("Pirlo played in Italy", inItaly[idByName["Andrea Pirlo"]] == true)
	check("Gerrard never played in Italy", not inItaly[idByName["Steven Gerrard"]])
end
-- Stat clues never call a player wrong just because we lack their numbers.
local statSeen = 0
for seed = 1, 60 do
	for _, q in QuestionBank.makeRound(bank, 7, Random.new(seed), { intlUnder = 100, capsOver = 100 }) do
		if q.kind == "intlUnder" or q.kind == "capsOver" then
			statSeen += 1
			check("stat clue has unsure set", q.unsure ~= nil)
			check("Messi (no stats, still playing) is unsure", (q.unsure :: any)[idByName["Lionel Messi"]] == true)
			for id in q.valid do
				check("a right answer is never unsure", not (q.unsure :: any)[id])
			end
		end
	end
end
check("stat clues made", statSeen > 0)
local i1 = QuestionBank.categoryOf("custom:HONOURS")
check("custom category", i1 == "HONOURS", i1)
check("new category", QuestionBank.categoryOf("clubDecade") == "ERAS")

print(("\n%d passed, %d failed"):format(passed, failed))
print(
	("%d players, %d clubs, %d nations and %d countries big enough for questions"):format(
		#players,
		#bank.clubs,
		#bank.nations,
		#bank.countries
	)
)
if failed > 0 then
	error("tests failed")
end
