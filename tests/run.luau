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
-- the game itself uses lookup (with autocorrect): the whole name locks in straight away
local pepeKind, pepeIds = AnswerMatcher.lookup(index, "pepe")
check("lookup whole name", pepeKind == "exact" and #pepeIds == 1 and pepeIds[1] == idByName["Pepe"])
check("short not fuzzy", #AnswerMatcher.candidates(index, "kant") == 0)
check("gibberish", #AnswerMatcher.candidates(index, "asdfghjk") == 0)
check("too short", #AnswerMatcher.candidates(index, "a") == 0)

-- autocorrect lookup ----------------------------------------------------------
local function look(typed: string): (string, { string })
	local kind, ids = AnswerMatcher.lookup(index, typed)
	local names = {}
	for _, id in ids do
		table.insert(names, players[id].name)
	end
	return kind, names
end
local k, n = look("Wayne Rooney")
check("lookup exact", k == "exact" and #n == 1 and n[1] == "Wayne Rooney", k)
k, n = look("viegil van dilk")
check("lookup corrects two typos", k == "corrected" and n[1] == "Virgil van Dijk", k .. " " .. tostring(n[1]))
k, n = look("lewandoski")
check("lookup corrects surname", k == "corrected" and n[1] == "Robert Lewandowski", k)
k, n = look("ibrahimovicc")
check("lookup corrects long surname", k == "corrected" and n[1] == "Zlatan Ibrahimović", k)
k, n = look("silva")
check("lookup shared surname gives several", k == "exact" and #n >= 2, k .. " " .. #n)
k = look("qwertyuiop")
check("lookup gibberish", k == "none", k)

-- speed with a big list: 5,000 made-up players, 300 misspelt lookups
do
	local syllables = { "ka", "lo", "mi", "ne", "ro", "sa", "ti", "vu", "be", "do", "fa", "gu", "ha", "ji", "ze", "an", "el", "or" }
	local rng = Random.new(99)
	local function word(len: number): string
		local out = {}
		for _ = 1, len do
			table.insert(out, syllables[rng:NextInteger(1, #syllables)])
		end
		return table.concat(out)
	end
	local big = {}
	for id = 1, 5000 do
		big[id] = { id = id, name = word(rng:NextInteger(2, 3)) .. " " .. word(rng:NextInteger(2, 4)) }
	end
	local t0 = os.clock()
	local bigIndex = AnswerMatcher.buildIndex(big)
	local built = os.clock() - t0
	t0 = os.clock()
	local found = 0
	for i = 1, 300 do
		local name = big[i * 13].name
		local typo = string.sub(name, 1, 3) .. "x" .. string.sub(name, 5) -- one wrong letter
		local kind, ids = AnswerMatcher.lookup(bigIndex, typo)
		if kind ~= "none" and table.find(ids, i * 13) then
			found += 1
		end
	end
	local perLookup = (os.clock() - t0) / 300 * 1000
	print(("big list: built in %.0f ms, %.2f ms per misspelt lookup, %d/300 corrected"):format(built * 1000, perLookup, found))
	check("big list lookups stay fast (< 15 ms each)", perLookup < 15, tostring(perLookup))
	check("big list corrects typos", found >= 290, tostring(found))
end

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

-- stadiums and saved profiles ------------------------------------------------
local Stadiums = require("../src/shared/Stadiums")
local ProfileSchema = require("../src/shared/ProfileSchema")

check("4 stadiums", #Stadiums.LIST == 4)
check("free stadium is tier 0", (Stadiums.byId(Stadiums.FREE) :: any).tier == 0)
for i, s in Stadiums.LIST do
	check("stadium tiers in order: " .. s.id, s.tier == i - 1)
	check("paid stadium has a price: " .. s.id, s.tier == 0 or s.suggestedPrice > 0)
end
check("best tier, nothing owned", Stadiums.bestTier({}) == 0)
check("best tier, mid owned", Stadiums.bestTier({ foundry = true }) == 2)
check("best tier ignores junk", Stadiums.bestTier({ nonsense = true }) == 0)
check("option ok", Stadiums.optionAllowed("seats", 1, 0))
check("option locked", not Stadiums.optionAllowed("pitch", 5, 2))
check("option unlocked", Stadiums.optionAllowed("pitch", 5, 3))
check("option out of range", not Stadiums.optionAllowed("seats", 99, 3))
check("option not whole", not Stadiums.optionAllowed("seats", 1.5, 3))
check("option bad key", not Stadiums.optionAllowed("roof", 1, 3))
check("option bad value type", not Stadiums.optionAllowed("seats", "1", 3))
local cleaned = Stadiums.cleanCustom({ seats = 8, accent = 7, pitch = 2, lights = "x" }, 0)
check("clean custom drops locked", cleaned.seats == 1 and cleaned.accent == 1)
check("clean custom keeps allowed", cleaned.pitch == 2 and cleaned.lights == 1)

local fresh = ProfileSchema.clean(nil) :: any
check("new profile", fresh ~= nil and fresh.stadium == "rec" and #fresh.trophies == 7 and fresh.trophies[7] == 0)
local fromJunk = ProfileSchema.clean({
	version = 1,
	trophies = { 3, -2, 1.7, "x", 0 / 0, 5, 1e99 },
	stadium = "wembley",
	owned = { "crown", "crown", "rec", "fake", 7 },
	custom = { seats = 2, pitch = 99 },
}) :: any
check("trophies cleaned", fromJunk.trophies[1] == 3 and fromJunk.trophies[2] == 0 and fromJunk.trophies[3] == 1 and fromJunk.trophies[4] == 0 and fromJunk.trophies[5] == 0 and fromJunk.trophies[6] == 5 and fromJunk.trophies[7] == ProfileSchema.MAX_TROPHIES)
check("unknown stadium -> free", fromJunk.stadium == "rec")
check("owned de-duplicated, free and junk dropped", #fromJunk.owned == 1 and fromJunk.owned[1] == "crown")
check("custom cleaned", fromJunk.custom.seats == 2 and fromJunk.custom.pitch == 1)
check("newer save is not touched", ProfileSchema.clean({ version = ProfileSchema.VERSION + 1 }) == nil)
local copy = ProfileSchema.serialise(fromJunk)
copy.trophies[1] = 999
check("serialise copies", fromJunk.trophies[1] == 3)
local roundTrip = ProfileSchema.clean(ProfileSchema.serialise(fromJunk)) :: any
check("round trip", roundTrip.trophies[6] == 5 and roundTrip.owned[1] == "crown" and roundTrip.custom.seats == 2)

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
