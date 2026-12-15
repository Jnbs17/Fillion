--!strict
--[[
	AnswerMatcher: turns whatever a player typed into one player from the list.

	It forgives:
	  * upper/lower case        "ROONEY"         -> Wayne Rooney
	  * accents                 "mbappe"         -> Kylian Mbappé
	  * spaces and punctuation  "alexanderarnold", "n golo kante"
	  * small typos             "lewandoski"     -> Robert Lewandowski
	  * surname only            "Haaland"        -> Erling Haaland

	This module has no Roblox-only code, so it can be tested outside Studio.
]]

local AnswerMatcher = {}

-- Accented letters -> plain letters (lower and upper case are both listed).
local FOLD_GROUPS: { [string]: string } = {
	a = "àáâãäåāăąǎÀÁÂÃÄÅĀĂĄǍ",
	c = "çćĉċčÇĆĈĊČ",
	d = "ďđĎĐ",
	e = "èéêëēĕėęěÈÉÊËĒĔĖĘĚ",
	g = "ĝğġģĜĞĠĢ",
	h = "ĥħĤĦ",
	i = "ìíîïĩīĭįıİÌÍÎÏĨĪĬĮI",
	j = "ĵĴ",
	k = "ķĶ",
	l = "ĺļľŀłĹĻĽĿŁ",
	n = "ñńņňŉÑŃŅŇ",
	o = "òóôõöøōŏőÒÓÔÕÖØŌŎŐ",
	r = "ŕŗřŔŖŘ",
	s = "śŝşšșŚŜŞŠȘ",
	t = "ţťŧțŢŤŦȚ",
	u = "ùúûüũūŭůűųÙÚÛÜŨŪŬŮŰŲ",
	w = "ŵŴ",
	y = "ýÿŷÝŸŶ",
	z = "źżžŹŻŽ",
	ss = "ß",
	ae = "æÆ",
	oe = "œŒ",
}

local FOLD: { [number]: string } = {}
for plain, accented in FOLD_GROUPS do
	for _, code in utf8.codes(accented) do
		FOLD[code] = plain
	end
end

--[[
	normalize("Kylian Mbappé!") -> "kylian mbappe"
	Lower case, no accents, only letters/digits, single spaces.
]]
function AnswerMatcher.normalize(text: string): string
	if not utf8.len(text) then
		return "" -- not valid UTF-8, treat as empty
	end
	local out = table.create(#text)
	for _, code in utf8.codes(text) do
		local folded = FOLD[code]
		if folded then
			table.insert(out, folded)
		elseif code < 128 then
			local ch = string.lower(string.char(code))
			if string.match(ch, "%w") then
				table.insert(out, ch)
			elseif ch == "'" or ch == "." then
				-- N'Golo -> ngolo, "Jr." -> jr : join without a space
			else
				table.insert(out, " ")
			end
		else
			table.insert(out, " ")
		end
	end
	local s = table.concat(out)
	s = string.gsub(s, "%s+", " ")
	s = string.match(s, "^%s*(.-)%s*$") or ""
	return s
end

-- "kylian mbappe" -> "kylianmbappe": spacing never matters.
local function compact(normalized: string): string
	return (string.gsub(normalized, " ", ""))
end

--[[
	Optimal string alignment distance: how many single-letter edits
	(add, remove, change, swap two neighbours) turn a into b.
	Stops early once it is sure the answer is above maxDistance, and only
	works out the cells near the diagonal (the rest can't be within range).
	Reuses its row buffers, so a big lookup doesn't create garbage.
]]
local rowA: { number } = {}
local rowB: { number } = {}
local rowC: { number } = {}
local BIG = 1e9

function AnswerMatcher.editDistance(a: string, b: string, maxDistance: number): number
	local la, lb = #a, #b
	if math.abs(la - lb) > maxDistance then
		return maxDistance + 1
	end
	if a == b then
		return 0
	end
	local prevPrev, prev, cur = rowA, rowB, rowC
	for j = 0, lb do
		prev[j + 1] = if j <= maxDistance then j else BIG
		prevPrev[j + 1] = BIG
	end
	for i = 1, la do
		local lo = math.max(1, i - maxDistance)
		local hi = math.min(lb, i + maxDistance)
		cur[1] = if i <= maxDistance then i else BIG
		if lo > 1 then
			cur[lo] = BIG -- cell just left of the band
		end
		local rowMin = cur[1]
		local ai = string.byte(a, i)
		local aPrev = if i > 1 then string.byte(a, i - 1) else -1
		for j = lo, hi do
			local bj = string.byte(b, j)
			local v = prev[j] + (if ai == bj then 0 else 1)
			local up = prev[j + 1] + 1
			if up < v then
				v = up
			end
			local left = cur[j] + 1
			if left < v then
				v = left
			end
			if j > 1 and ai == string.byte(b, j - 1) and aPrev == bj then
				local swap = prevPrev[j - 1] + 1
				if swap < v then
					v = swap
				end
			end
			cur[j + 1] = v
			if v < rowMin then
				rowMin = v
			end
		end
		if hi + 2 <= lb + 1 then
			cur[hi + 2] = BIG -- cell just right of the band
		end
		if rowMin > maxDistance then
			return maxDistance + 1
		end
		prevPrev, prev, cur = prev, cur, prevPrev
	end
	local result = prev[lb + 1]
	return if result > maxDistance then maxDistance + 1 else result
end

-- Which letters a key contains, as bits (a = bit 0 ... z = bit 25, digits share bit 26).
local function letterMask(key: string): number
	local mask = 0
	for i = 1, #key do
		local c = string.byte(key, i)
		local bit = if c >= 97 and c <= 122 then c - 97 else 26
		mask = bit32.bor(mask, bit32.lshift(1, bit))
	end
	return mask
end

local function countBits(x: number): number
	local n = 0
	while x ~= 0 do
		x = bit32.band(x, x - 1)
		n += 1
	end
	return n
end

-- How many typos we forgive depends on how long the typed answer is.
function AnswerMatcher.allowedTypos(length: number): number
	if length <= 4 then
		return 0
	elseif length <= 8 then
		return 1
	elseif length <= 12 then
		return 2
	else
		return 3
	end
end

export type Entry = { id: number, name: string }

type KeyItem = { key: string, ids: { number }, mask: number }

export type Index = {
	keys: { KeyItem },
	byKey: { [string]: { number } },
	byLength: { [number]: { KeyItem } }, -- keys grouped by length, so typo search stays fast on big lists
	full: { [string]: { number } }, -- whole names only, e.g. "pepe" for Pepe
}

local function addKey(index: Index, key: string, id: number)
	if #key < 2 then
		return
	end
	local list = index.byKey[key]
	if not list then
		list = {}
		index.byKey[key] = list
		local item = { key = key, ids = list, mask = letterMask(key) }
		table.insert(index.keys, item)
		local bucket = index.byLength[#key]
		if not bucket then
			bucket = {}
			index.byLength[#key] = bucket
		end
		table.insert(bucket, item)
	end
	if not table.find(list, id) then
		table.insert(list, id)
	end
end

--[[
	Build the lookup once at startup.
	For "Robin van Persie" the keys are: robinvanpersie, vanpersie, persie,
	plus any aliases ("RVP").
]]
function AnswerMatcher.buildIndex(entries: { { id: number, name: string, aliases: { string }? } }): Index
	local index: Index = { keys = {}, byKey = {}, byLength = {}, full = {} }
	for _, entry in entries do
		local norm = AnswerMatcher.normalize(entry.name)
		addKey(index, compact(norm), entry.id)
		local fullKey = compact(norm)
		index.full[fullKey] = index.full[fullKey] or {}
		table.insert(index.full[fullKey], entry.id)
		local words = string.split(norm, " ")
		for start = 2, #words do
			addKey(index, table.concat(words, "", start), entry.id)
		end
		if entry.aliases then
			for _, alias in entry.aliases do
				addKey(index, compact(AnswerMatcher.normalize(alias)), entry.id)
			end
		end
	end
	return index
end

export type LookupKind = "exact" | "corrected" | "none"

--[[
	Look a typed answer up in the WHOLE player list (never just the players
	who fit the clue, so a suggestion gives nothing away).

	  "exact", ids      typed a name we know (any case/accents/spacing);
	                    several ids if a surname is shared ("Silva")
	  "corrected", ids  typo: the closest names, fewest edits first
	  "none", {}        nothing close enough

	Only keys within the allowed number of typos in LENGTH are compared, so
	this stays quick even with thousands of players.
]]
function AnswerMatcher.lookup(index: Index, typed: string): (LookupKind, { number })
	local key = compact(AnswerMatcher.normalize(typed))
	if #key < 2 then
		return "none", {}
	end
	local exact = index.byKey[key]
	if exact then
		-- Typing a player's whole name means that player, even when it is also
		-- someone else's surname: "Pepe" is Pepe, not Nicolas Pépé.
		local whole = index.full[key]
		if #exact > 1 and whole and #whole == 1 then
			return "exact", { whole[1] }
		end
		return "exact", table.clone(exact)
	end
	local maxTypos = AnswerMatcher.allowedTypos(#key)
	if maxTypos == 0 then
		return "none", {}
	end
	local best = maxTypos + 1
	local found: { number } = {}
	local mask = letterMask(key)
	for len = #key - maxTypos, #key + maxTypos do
		local bucket = index.byLength[len]
		if bucket then
			for _, item in bucket do
				-- Quick filter: each edit can add or remove at most 2 different letters.
				if countBits(bit32.bxor(mask, item.mask)) > 2 * math.min(best, maxTypos) then
					continue
				end
				local d = AnswerMatcher.editDistance(key, item.key, math.min(best, maxTypos))
				if d < best then
					best = d
					found = table.clone(item.ids)
				elseif d == best then
					for _, id in item.ids do
						if not table.find(found, id) then
							table.insert(found, id)
						end
					end
				end
			end
		end
	end
	if best > maxTypos then
		return "none", {}
	end
	return "corrected", found
end

--[[
	Every player the typed text could mean. Exact matches win; if there are
	none, the closest typo matches (within the allowed number of typos).
]]
function AnswerMatcher.candidates(index: Index, typed: string): { number }
	local _, ids = AnswerMatcher.lookup(index, typed)
	return ids
end

export type Identified = "match" | "unknown" | "ambiguous"

--[[
	Work out which player someone meant, for a question where `valid` is the
	set of player ids that fit.

	  "match", id    one player: id fits the question (right) or doesn't (wrong)
	  "unknown"      nobody in the list by that name
	  "ambiguous"    could be several players: ask for a first name

	"Ronaldo" on an Al Nassr question means Cristiano (the only one who fits);
	on a Real Madrid question both fit, so it's ambiguous.
]]
function AnswerMatcher.identify(index: Index, typed: string, valid: { [number]: boolean }): (Identified, number?)
	local ids = AnswerMatcher.candidates(index, typed)
	if #ids == 0 then
		return "unknown", nil
	end
	if #ids == 1 then
		return "match", ids[1]
	end
	local fitting: { number } = {}
	for _, id in ids do
		if valid[id] then
			table.insert(fitting, id)
		end
	end
	if #fitting == 1 then
		return "match", fitting[1]
	end
	-- Typing a player's whole name means that player, even when it is also
	-- someone else's surname: "Pepe" is Pepe, not Nicolas Pépé.
	local whole = index.full[compact(AnswerMatcher.normalize(typed))]
	if whole and #whole == 1 and (#fitting == 0 or table.find(fitting, whole[1])) then
		return "match", whole[1]
	end
	return "ambiguous", nil
end

return AnswerMatcher
