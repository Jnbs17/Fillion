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
	Stops early once it is sure the answer is above maxDistance.
]]
function AnswerMatcher.editDistance(a: string, b: string, maxDistance: number): number
	local la, lb = #a, #b
	if math.abs(la - lb) > maxDistance then
		return maxDistance + 1
	end
	if a == b then
		return 0
	end
	local prevPrev: { number } = {}
	local prev: { number } = table.create(lb + 1, 0)
	for j = 0, lb do
		prev[j + 1] = j
	end
	for i = 1, la do
		local cur: { number } = table.create(lb + 1, 0)
		cur[1] = i
		local rowMin = i
		local ai = string.byte(a, i)
		for j = 1, lb do
			local bj = string.byte(b, j)
			local cost = if ai == bj then 0 else 1
			local v = math.min(prev[j + 1] + 1, cur[j] + 1, prev[j] + cost)
			if i > 1 and j > 1 and ai == string.byte(b, j - 1) and string.byte(a, i - 1) == bj then
				v = math.min(v, prevPrev[j - 1] + 1)
			end
			cur[j + 1] = v
			if v < rowMin then
				rowMin = v
			end
		end
		if rowMin > maxDistance then
			return maxDistance + 1
		end
		prevPrev = prev
		prev = cur
	end
	return prev[lb + 1]
end

-- How many typos we forgive depends on how long the typed answer is.
function AnswerMatcher.allowedTypos(length: number): number
	if length <= 4 then
		return 0
	elseif length <= 8 then
		return 1
	else
		return 2
	end
end

export type Entry = { id: number, name: string }

export type Index = {
	keys: { { key: string, ids: { number } } },
	byKey: { [string]: { number } },
}

local function addKey(index: Index, key: string, id: number)
	if #key < 2 then
		return
	end
	local list = index.byKey[key]
	if not list then
		list = {}
		index.byKey[key] = list
		table.insert(index.keys, { key = key, ids = list })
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
	local index: Index = { keys = {}, byKey = {} }
	for _, entry in entries do
		local norm = AnswerMatcher.normalize(entry.name)
		addKey(index, compact(norm), entry.id)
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

--[[
	Every player the typed text could mean. Exact matches win; if there are
	none, the closest typo matches (within the allowed number of typos).
]]
function AnswerMatcher.candidates(index: Index, typed: string): { number }
	local key = compact(AnswerMatcher.normalize(typed))
	if #key < 2 then
		return {}
	end
	local exact = index.byKey[key]
	if exact then
		return table.clone(exact)
	end
	local maxTypos = AnswerMatcher.allowedTypos(#key)
	if maxTypos == 0 then
		return {}
	end
	local best = maxTypos + 1
	local found: { number } = {}
	for _, item in index.keys do
		local d = AnswerMatcher.editDistance(key, item.key, math.min(best, maxTypos))
		if d < best then
			best = d
			found = table.clone(item.ids)
		elseif d == best and d <= maxTypos then
			for _, id in item.ids do
				if not table.find(found, id) then
					table.insert(found, id)
				end
			end
		end
	end
	if best > maxTypos then
		return {}
	end
	return found
end

export type Verdict = "correct" | "repeat" | "taken" | "wrong" | "unknown" | "ambiguous"

--[[
	Decide one answer.
	  valid      set of player ids that fit the question
	  usedByMe   ids this player already named this question
	  takenBy    ids someone else already named (shared mode), id -> who
	Returns the verdict and, when it is about one player, that player's id.
]]
function AnswerMatcher.judge(
	index: Index,
	typed: string,
	valid: { [number]: boolean },
	usedByMe: { [number]: boolean },
	takenBy: { [number]: string }?
): (Verdict, number?)
	local ids = AnswerMatcher.candidates(index, typed)
	if #ids == 0 then
		return "unknown", nil
	end

	-- Prefer the players who actually fit the question ("Ronaldo" on a
	-- Real Madrid question could be either Ronaldo; both fit).
	local fitting: { number } = {}
	for _, id in ids do
		if valid[id] then
			table.insert(fitting, id)
		end
	end

	if #fitting == 0 then
		if #ids == 1 then
			return "wrong", ids[1]
		end
		return "wrong", nil
	end

	-- Drop the ones this player already used, so "Silva" can mean the other Silva.
	local fresh: { number } = {}
	for _, id in fitting do
		if not usedByMe[id] then
			table.insert(fresh, id)
		end
	end
	if #fresh == 0 then
		return "repeat", fitting[1]
	end

	local open: { number } = {}
	for _, id in fresh do
		if not (takenBy and takenBy[id]) then
			table.insert(open, id)
		end
	end
	if #open == 0 then
		return "taken", fresh[1]
	end
	if #open > 1 then
		return "ambiguous", nil
	end
	return "correct", open[1]
end

return AnswerMatcher
