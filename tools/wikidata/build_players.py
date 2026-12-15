"""
Builds src/server/Data/WikidataPlayers.luau and src/server/Data/Clubs.luau
from Wikidata (https://www.wikidata.org, data is CC0: free to reuse).

    python3 tools/wikidata/build_players.py fetch    # download (about 30 min)
    python3 tools/wikidata/build_players.py fetch-extra  # add current squads + extra_titles.txt
    python3 tools/wikidata/build_players.py fetch-recent # everyone in recent_leagues.txt since 2023 (~40 min)
    python3 tools/wikidata/build_players.py fetch-caps   # caps/goals from Wikipedia's country lists
    python3 tools/wikidata/build_players.py build    # write the Luau files

`fetch` saves raw answers in tools/wikidata/cache/ (not committed), so
`build` can be re-run quickly after changing a rule or a club name.

What is taken from Wikidata, per player: English name, birth year, senior
national team, position, clubs ("member of sports team") and, for players
whose national-team career ended by 2024, their caps and goals.
How famous a player is (fame 1-5) comes from how many Wikipedia language
editions have an article on them.

Hand-written players in Players.luau always win over these: a player
already there is skipped here.
"""

import csv
import datetime
import json
import os
import re
import subprocess
import sys
import time
import unicodedata
import urllib.parse

sys.path.insert(0, os.path.dirname(__file__))
from clubnames import clean, country_of, fold  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CACHE = os.path.join(HERE, "cache")
DATA = os.path.join(ROOT, "src", "server", "Data")
UA = "fillion-data-builder/0.2 (football quiz; https://github.com/jnbs17/fillion)"
SPARQL = "https://query.wikidata.org/sparql"

MIN_SITELINKS = 30  # Wikipedia editions with an article on the player
DETAIL_QUERY = """SELECT ?p ?pLabel ?born ?sport ?sportLabel ?pos ?posLabel ?team ?teamLabel ?start ?end ?apps ?goals ?tcountryLabel ?ttype ?sl WHERE {
 VALUES ?p { %s }
 ?p wikibase:sitelinks ?sl.
 OPTIONAL { ?p wdt:P569 ?born. }
 OPTIONAL { ?p wdt:P1532 ?sport. }
 OPTIONAL { ?p wdt:P413 ?pos. }
 OPTIONAL { ?p p:P54 ?st. ?st ps:P54 ?team. ?st wikibase:rank ?rk. FILTER(?rk != wikibase:DeprecatedRank)
   OPTIONAL { ?st pq:P580 ?start. } OPTIONAL { ?st pq:P582 ?end. }
   OPTIONAL { ?st pq:P1350 ?apps. } OPTIONAL { ?st pq:P1351 ?goals. }
   OPTIONAL { ?team wdt:P17 ?tcountry. } OPTIONAL { ?team wdt:P31 ?ttype. } }
 SERVICE wikibase:label { bd:serviceParam wikibase:language "en". }
}"""


def sparql(query: str, accept: str = "application/sparql-results+json") -> str:
    for attempt in range(5):
        r = subprocess.run(
            ["curl", "-s", "-m", "280", "-G", SPARQL, "-H", "User-Agent: " + UA, "-H", "Accept: " + accept,
             "--data-urlencode", "query=" + query],
            capture_output=True, text=True,
        )
        if r.returncode == 0 and r.stdout.strip().startswith(("{", "?", "p")):
            return r.stdout
        time.sleep(10 * (attempt + 1))
    raise RuntimeError("Wikidata query failed")


def fetch():
    os.makedirs(CACHE, exist_ok=True)
    ids_csv = sparql(
        "SELECT ?p WHERE { ?p wdt:P106 wd:Q937857; wdt:P21 wd:Q6581097; wikibase:sitelinks ?sl. "
        f"FILTER(?sl >= {MIN_SITELINKS}) }}",
        "text/csv",
    )
    ids = [r[0].rsplit("/", 1)[1] for r in csv.reader(ids_csv.splitlines()) if r and r[0].startswith("http")]
    print(len(ids), "footballers to fetch")
    rows = []
    for i in range(0, len(ids), 60):
        vals = " ".join("wd:" + q for q in ids[i:i + 60])
        rows += json.loads(sparql(DETAIL_QUERY % vals))["results"]["bindings"]
        print(i, len(rows), file=sys.stderr)
    with open(os.path.join(CACHE, "raw.json"), "w") as f:
        json.dump({"fetched": datetime.date.today().isoformat(), "rows": rows}, f)


def title_qids(titles):
    """English Wikipedia titles -> Wikidata ids (asks Wikidata, not Wikipedia)."""
    out = {}
    for i in range(0, len(titles), 100):
        vals = " ".join(json.dumps(t, ensure_ascii=False) + "@en" for t in titles[i:i + 100])
        res = json.loads(sparql("SELECT ?p ?title WHERE { VALUES ?title { " + vals + " } ?a schema:name ?title; "
                                "schema:isPartOf <https://en.wikipedia.org/>; schema:about ?p. }"))
        for b in res["results"]["bindings"]:
            out[b["title"]["value"]] = b["p"]["value"].rsplit("/", 1)[1]
    missing = [t for t in titles if t not in out]
    if missing:
        print("no Wikidata item for:", missing, file=sys.stderr)
    return out


def lines_of(name):
    path = os.path.join(HERE, name)
    if not os.path.exists(path):
        return []
    return [l.strip() for l in open(path, encoding="utf-8") if l.strip() and not l.startswith("#")]


def fetch_extra():
    """Players who must be in the list even if not famous: everyone in
    extra_titles.txt, and the current squads of the clubs in current_clubs.txt."""
    path = os.path.join(CACHE, "raw.json")
    raw = json.load(open(path))
    have = {b["p"]["value"].rsplit("/", 1)[1] for b in raw["rows"]}
    extra = set(title_qids(lines_of("extra_titles.txt")).values())
    raw["named"] = sorted(extra)
    clubs = list(title_qids(lines_of("current_clubs.txt")).values())
    squad_csv = sparql(
        "SELECT DISTINCT ?p WHERE { VALUES ?team { " + " ".join("wd:" + c for c in clubs) + " } "
        "?p p:P54 ?st. ?st ps:P54 ?team. FILTER NOT EXISTS { ?st pq:P582 ?end. } "
        "?p wdt:P106 wd:Q937857; wdt:P21 wd:Q6581097; wdt:P569 ?born. FILTER(YEAR(?born) >= 1985) }",
        "text/csv",
    )
    extra |= {r[0].rsplit("/", 1)[1] for r in csv.reader(squad_csv.splitlines()) if r and r[0].startswith("http")}
    todo = sorted(extra - have)
    print(len(extra), "always-include players,", len(todo), "to fetch")
    for i in range(0, len(todo), 60):
        vals = " ".join("wd:" + q for q in todo[i:i + 60])
        raw["rows"] += json.loads(sparql(DETAIL_QUERY % vals))["results"]["bindings"]
    raw["always"] = sorted(extra)
    with open(path, "w") as f:
        json.dump(raw, f)


def get_json(url):
    # Wikimedia limits how fast anyone may ask; wait longer after each refusal.
    for attempt in range(8):
        r = subprocess.run(["curl", "-s", "-m", "90", "-A", UA, url], capture_output=True, text=True)
        try:
            return json.loads(r.stdout)
        except ValueError:
            print("waiting (rate limit):", r.stdout[:60].replace("\n", " "), file=sys.stderr)
            time.sleep(30 * 2 ** attempt)
    raise RuntimeError("request kept failing: " + url[:120])


# Wikipedia pages that list a country's internationals with their caps and
# goals. Add more lines to cover more countries.
CAPS_PAGES = [
    "List of England international footballers",
    "List of France international footballers",
    "List of Spain international footballers",
    "List of Germany international footballers",
    "List of Italy international footballers",
    "List of Netherlands international footballers",
    "List of Portugal international footballers",
    "List of Belgium international footballers",
    "List of Brazil international footballers",
    "List of Argentina international footballers",
    "List of Uruguay international footballers",
    "List of Scotland international footballers",
    "List of Wales international footballers",
    "List of Republic of Ireland international footballers",
    "List of Northern Ireland international footballers",
    "List of Denmark international footballers",
    "List of Sweden international footballers",
    "List of Norway international footballers",
    "List of Croatia international footballers",
    "List of Poland international footballers",
    "List of Czech Republic international footballers",
    "List of Switzerland international footballers",
    "List of Austria international footballers",
    "List of Turkey international footballers",
    "List of Greece international footballers",
    "List of Russia international footballers",
    "List of Serbia international footballers",
    "List of United States men's national soccer team players",
    "List of Mexico international footballers",
    "List of Colombia international footballers",
    "List of Chile international footballers",
    "List of Nigeria international footballers",
    "List of Ghana international footballers",
    "List of Cameroon international footballers",
    "List of Ivory Coast international footballers",
    "List of Senegal international footballers",
    "List of Egypt international footballers",
    "List of Morocco international footballers",
    "List of Japan international footballers",
    "List of South Korea international footballers",
    "List of Australia international soccer players",
    "List of men's footballers with 100 or more international caps",
    "List of men's footballers with 50 or more international goals",
]
DATE_RE = re.compile(r"(\d{1,2}) (January|February|March|April|May|June|July|August|September|October|November|December) (\d{4})")


def parse_caps_page(text, goals_first=False):
    """[(title, caps, goals, last_year, still_open)] from a list-of-internationals page."""
    out = []
    for row in re.split(r"\n\|-", text):
        bare = re.sub(r"<ref[^>]*/>|<ref[^>]*>.*?</ref>", "", row, flags=re.S)
        name = re.search(r"\{\{sort ?name\|([^|}]+)\|([^|}]+)(?:\|([^|}]+))?", bare)
        if name:
            title = (name.group(3) or f"{name.group(1)} {name.group(2)}").strip()
        else:
            link = re.search(r"\[\[([^\]|#]+)(?:\|[^\]]*)?\]\]", bare)
            if not link or link.group(1).startswith(("File:", "List of")):
                continue
            title = link.group(1).strip()
        # Cells, with {{nts|12}} and [[...|12]] turned into plain numbers.
        flat = re.sub(r"\{\{(?:nts|ntsh|sort)\|(\d+)[^}]*\}\}", r"\1", bare)
        flat = re.sub(r"\[\[[^\]|]*\|(\d+)\]\]", r"\1", flat)
        cells = [re.sub(r"^[^|]*\|(?!\|)", "", c).strip() for c in re.split(r"\n[|!]|\|\||!!", flat)]
        nums = [int(c) for c in cells if re.fullmatch(r"\d{1,3}", c)]
        if len(nums) < 2:
            continue
        # The first number is often a rank; caps and goals are the last pair
        # before any dates, so take the two numbers after the name cell.
        name_at = next((i for i, c in enumerate(cells) if title.split(" ")[-1] in c or "sortname" in c), 0)
        after = [int(c) for c in cells[name_at + 1:] if re.fullmatch(r"\d{1,3}", c)]
        if len(after) < 2:
            continue
        caps, goals = (after[1], after[0]) if goals_first else (after[0], after[1])
        if goals > caps or caps == 0:
            continue
        years = [int(m.group(3)) for m in DATE_RE.finditer(bare)]
        spans = re.findall(r"(\d{4})\s*[–-]\s*(\d{4})?", bare)
        still_open = any(not end for _, end in spans)
        years += [int(e) for _, e in spans if e]
        out.append((title, caps, goals, max(years) if years else None, still_open))
    return out


def fetch_caps():
    """Caps and goals from Wikipedia's lists of internationals (a second
    source, to check Wikidata's numbers)."""
    found = {}
    for page in CAPS_PAGES:
        url = "https://en.wikipedia.org/w/index.php?" + urllib.parse.urlencode({"title": page, "action": "raw"})
        r = subprocess.run(["curl", "-s", "-L", "-m", "90", "-A", UA, url], capture_output=True, text=True)
        goals_first = "goals" in page
        rows = parse_caps_page(r.stdout, goals_first) if r.returncode == 0 and not r.stdout.startswith("<") else []
        print(f"{len(rows):5} rows  {page}", file=sys.stderr)
        for t, c, g, y, still in rows:
            # The same player can be on two pages; keep the higher cap count (newer).
            if t not in found or c > found[t][0]:
                found[t] = (c, g, y, page, still)
        time.sleep(3)
    ids = title_qids(sorted(found))
    out = {ids[t]: {"caps": v[0], "goals": v[1], "last": v[2], "page": v[3], "open": v[4], "title": t}
           for t, v in found.items() if t in ids}
    with open(os.path.join(CACHE, "caps_lists.json"), "w") as f:
        json.dump({"fetched": datetime.date.today().isoformat(), "players": out}, f)
    print(len(out), "players with caps from Wikipedia lists")


# Club pages whose Wikipedia link in season tables is a redirect.
CLUB_TITLE_FIX = {
    "Al Nassr FC": "Al-Nassr FC", "Al-Hilal SFC": "Al Hilal SFC", "Paris Saint-Germain F.C.": "Paris Saint-Germain FC",
    "Stade Rennais F.C.": "Stade Rennais FC", "Clermont Foot": "Clermont Foot 63",
}


def fetch_recent():
    """Everyone who has been at a club in recent_leagues.txt since 2023."""
    titles = set()
    for page in lines_of("recent_leagues.txt"):
        url = "https://en.wikipedia.org/w/index.php?" + urllib.parse.urlencode({"title": page, "action": "raw"})
        text = subprocess.run(["curl", "-s", "-m", "60", "-A", UA, url], capture_output=True, text=True).stdout
        found = re.findall(r"\|\s*name_[A-Z0-9]{2,4}\s*=\s*\[\[([^\]|]+)", text)
        print(f"{len(set(found)):3} clubs  {page}", file=sys.stderr)
        titles |= {CLUB_TITLE_FIX.get(t, t) for t in found}
        time.sleep(2)
    clubs = sorted(set(title_qids(sorted(titles)).values()))
    players = set()
    for i in range(0, len(clubs), 25):
        vals = " ".join("wd:" + c for c in clubs[i:i + 25])
        out = sparql("SELECT DISTINCT ?p WHERE { VALUES ?team { " + vals + " } ?p p:P54 ?st. ?st ps:P54 ?team. "
                     "OPTIONAL { ?st pq:P582 ?end. } FILTER(!BOUND(?end) || YEAR(?end) >= 2023) "
                     "?p wdt:P106 wd:Q937857; wdt:P21 wd:Q6581097; wdt:P569 ?born. FILTER(YEAR(?born) >= 1980) }",
                     "text/csv")
        players |= {r[0].rsplit("/", 1)[1] for r in csv.reader(out.splitlines()) if r and r[0].startswith("http")}
    path = os.path.join(CACHE, "raw.json")
    raw = json.load(open(path))
    have = {b["p"]["value"].rsplit("/", 1)[1] for b in raw["rows"]}
    todo = sorted(players - have)
    print(len(clubs), "clubs,", len(players), "players,", len(todo), "to fetch", file=sys.stderr)
    for i in range(0, len(todo), 60):
        vals = " ".join("wd:" + q for q in todo[i:i + 60])
        raw["rows"] += json.loads(sparql(DETAIL_QUERY % vals))["results"]["bindings"]
        if i % 1200 == 0:
            print(i, file=sys.stderr)
    raw["recent"] = sorted(players)
    # Citizenship, for uncapped players with no "country for sport".
    cit = {}
    ids = sorted(players)
    for i in range(0, len(ids), 400):
        vals = " ".join("wd:" + q for q in ids[i:i + 400])
        res = json.loads(sparql("SELECT ?p ?cLabel WHERE { VALUES ?p { " + vals + " } ?p wdt:P27 ?c. "
                                "SERVICE wikibase:label { bd:serviceParam wikibase:language \"en\". } }"))
        for b in res["results"]["bindings"]:
            cit.setdefault(b["p"]["value"].rsplit("/", 1)[1], []).append(b["cLabel"]["value"])
    raw["citizenship"] = cit
    with open(path, "w") as f:
        json.dump(raw, f)


# ---------------------------------------------------------------------------

NT_TYPES = {"Q135408445", "Q6979593", "Q23901123", "Q23901137", "Q23904671", "Q23904672", "Q23759293", "Q94579592"}
NT_RE = re.compile(r"^(.*?) (?:men's )?national (?:association )?(?:football|soccer) team$")
NOT_SENIOR_NT = re.compile(r"under|olympic|youth|amateur|futsal|beach|military|A2|Α2|-2|League XI| B ", re.I)
NOT_A_NATION = {"Catalonia", "Galicia", "Corsica", "Basque Country", "United Kingdom", "Andalusia"}
NATION_FIX = {
    "Czechia": "Czech Republic",
    "Canadian": "Canada",
    "Türkiye": "Turkey",
    "People's Republic of China": "China",
}
RESERVE_RE = re.compile(
    r"( II\b| B\b| C\b| U-?\d\d\b|Castilla|Atlètic|Mestalla|Sevilla Atlético|^Jong |Reserves|Youth|Academy|Primavera|"
    r"under-\d\d| Amateure|Juvenil| season$)",
    re.I,
)
POS = {
    "goalkeeper": "GK", "goaltender": "GK",
    "defender": "DEF", "centre-back": "DEF", "full-back": "DEF", "sweeper": "DEF", "wing-back": "DEF",
    "midfielder": "MID", "wing half": "MID", "attacking midfielder": "MID", "defensive midfielder": "MID",
    "central midfielder": "MID", "playmaker": "MID", "left midfielder": "MID", "right midfielder": "MID",
    "forward": "FWD", "centre-forward": "FWD", "winger": "FWD", "left winger": "FWD", "right winger": "FWD",
    "inside forward": "FWD", "second striker": "FWD", "striker": "FWD", "attacker": "FWD",
}
TOP_COUNTRIES = {"England", "Spain", "Italy", "Germany", "France"}
BIG_COUNTRIES = TOP_COUNTRIES | {"Netherlands", "Portugal", "Scotland", "Turkey", "Belgium", "United States",
                                 "Saudi Arabia", "Brazil", "Argentina"}


def year(v):
    return int(v[:4]) if v and re.match(r"^\d{4}", v) else None


def num(v):
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return None


def group(rows):
    P = {}
    for b in rows:
        g = lambda k: b[k]["value"] if k in b else None  # noqa: E731
        q = g("p").rsplit("/", 1)[1]
        d = P.setdefault(q, {"qid": q, "name": g("pLabel"), "born": g("born"), "sl": int(g("sl")), "sport": set(),
                             "pos": set(), "teams": {}})
        if g("sportLabel"):
            d["sport"].add(g("sportLabel"))
        if g("posLabel"):
            d["pos"].add(g("posLabel"))
        if g("team"):
            tq = g("team").rsplit("/", 1)[1]
            T = d["teams"].setdefault(tq, {"label": g("teamLabel"), "country": set(), "type": set(), "stints": set()})
            if g("tcountryLabel"):
                T["country"].add(g("tcountryLabel"))
            if g("ttype"):
                T["type"].add(g("ttype").rsplit("/", 1)[1])
            T["stints"].add((g("start"), g("end"), g("apps"), g("goals")))
    return P


def position(labels):
    votes = {}
    for l in labels:
        if l in POS:
            votes[POS[l]] = votes.get(POS[l], 0) + 1
    if not votes:
        return None
    if "GK" in votes:
        return "GK"
    order = ["FWD", "DEF", "MID"]
    return max(votes, key=lambda k: (votes[k], -order.index(k)))


CITIZENSHIP = {}  # filled by build() from the cache


def process(d):
    born = year(d["born"])
    if not born or born < 1935:
        return None
    pos = position(d["pos"])
    if not pos:
        return None
    nations = []  # (nation, caps, goals, last_end, open_ended)
    clubs = {}
    for tq, T in d["teams"].items():
        label = T["label"] or ""
        is_nt = bool(set(T["type"]) & NT_TYPES) or "national" in label.lower()
        if is_nt:
            m = NT_RE.match(label)
            if not m or NOT_SENIOR_NT.search(label):
                continue
            nation = NATION_FIX.get(m.group(1), m.group(1))
            if nation in NOT_A_NATION:
                continue
            caps = goals = 0
            known = True
            ends = []
            open_ended = False
            for (s, e, a, g) in T["stints"]:
                if num(a) is None or (num(g) or 0) < 0:  # goalkeepers: goals conceded
                    known = False
                caps += num(a) or 0
                goals += num(g) or 0
                if e:
                    ends.append(year(e))
                else:
                    open_ended = True
            nations.append({"nation": nation, "caps": caps if known else None, "goals": goals if known else None,
                            "end": max(ends) if ends else None, "open": open_ended})
            continue
        if not label or re.match(r"^Q\d+$", label) or RESERVE_RE.search(label):
            continue
        keep = False
        for (s, e, a, g) in T["stints"]:
            if num(a) == 0:
                continue
            ey = year(e)
            if ey is not None and ey <= born + 17:  # youth football
                continue
            keep = True
        if not keep:
            continue
        name = clean(label)
        country = country_of(name, sorted(T["country"]))
        if not country:  # not a real club (e.g. a one-off select team)
            continue
        first = min((year(s) or 9999) for (s, e, a, g) in T["stints"])
        clubs[name] = {"country": country, "first": first, "wd": label}
    if not clubs:
        return None
    if nations:
        nations.sort(key=lambda n: (n["caps"] or 0), reverse=True)
        nat = nations[0]
        nation = nat["nation"]
    else:
        sport = [NATION_FIX.get(s, s) for s in d["sport"] if s not in NOT_A_NATION]
        if not sport:  # uncapped: fall back on a single citizenship
            cit = [NATION_FIX.get(c, c) for c in set(CITIZENSHIP.get(d["qid"], []))]
            cit = ["Netherlands" if c == "Kingdom of the Netherlands" else c for c in cit]
            sport = [c for c in cit if c not in NOT_A_NATION]
        if len(sport) != 1:
            return None
        nation, nat = sport[0], None
    rec = {
        "qid": d["qid"],
        "name": d["name"],
        "nation": nation,
        "pos": pos,
        "born": born,
        "clubs": [c for c, _ in sorted(clubs.items(), key=lambda kv: (kv[1]["first"], kv[0]))],
        "clubInfo": clubs,
        "sl": d["sl"],
    }
    # Caps and goals only once the international career is clearly over.
    if nat and nat["caps"] and nat["goals"] is not None and not nat["open"] and nat["end"] and nat["end"] <= 2024 \
            and (born <= 1988 or nat["end"] <= 2021) and nat["goals"] <= nat["caps"]:
        rec["intl"] = (nat["caps"], nat["goals"])
    return rec


def wanted(r, always=frozenset(), named=frozenset(), recent=frozenset()):
    """Which players make the list: famous ones, plus anyone well known who
    played in one of the big leagues fans follow."""
    if r["qid"] in named:
        return True
    if r["qid"] in always and r["sl"] >= 12:  # current squad, and notable enough
        return True
    if r["qid"] in recent and r["sl"] >= 3:  # in a big league since 2023
        return True
    countries = {r["clubInfo"][c]["country"] for c in r["clubs"]}
    if countries & TOP_COUNTRIES:
        return r["sl"] >= 30
    if countries & BIG_COUNTRIES:
        return r["sl"] >= 40
    # Never played in a league most fans follow: only real household names.
    # (Some countries' Wikipedias cover their own league very fully, which
    # would otherwise flood the list with local players.)
    return r["sl"] >= 80


def fame(sl):
    if sl >= 120:
        return 1
    if sl >= 85:
        return 2
    if sl >= 55:
        return 3
    if sl >= 40:
        return 4
    return 5


def norm(s):
    s = unicodedata.normalize("NFKD", s.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]", "", s.replace("ø", "o").replace("ı", "i"))


def hand_players():
    src = open(os.path.join(DATA, "Players.luau"), encoding="utf-8").read()
    out = []
    for m in re.finditer(r'\{ name = "([^"]+)",(?: aliases = \{([^}]*)\},)? nation = "([^"]+)"[^\n]*?clubs = \{([^}]*)\}', src):
        aliases = re.findall(r'"([^"]+)"', m.group(2) or "")
        out.append({"name": m.group(1), "aliases": aliases, "nation": m.group(3),
                    "clubs": re.findall(r'"([^"]+)"', m.group(4))})
    return out


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build():
    raw = json.load(open(os.path.join(CACHE, "raw.json")))
    P = group(raw["rows"])
    CITIZENSHIP.update(raw.get("citizenship", {}))
    recs = [r for r in (process(d) for d in P.values()) if r]
    always = frozenset(raw.get("always", []))
    named = frozenset(raw.get("named", []))
    recent = frozenset(raw.get("recent", []))
    # Caps and goals: Wikidata's numbers are about 5% wrong, so they are only
    # used when Wikipedia's list of that country's internationals agrees.
    # A player in such a list whose last cap was in 2023 or earlier gets the
    # list's numbers even if Wikidata has none.
    cl_path = os.path.join(CACHE, "caps_lists.json")
    caps_lists = json.load(open(cl_path))["players"] if os.path.exists(cl_path) else {}
    # How often each list agrees with Wikidata: only lists that agree at least
    # 90% of the time are trusted on their own (others may be read wrongly).
    agree = {}
    for r in recs:
        cl = caps_lists.get(r["qid"])
        if cl and "intl" in r:
            a = agree.setdefault(cl["page"], [0, 0])
            a[0 if (cl["caps"], cl["goals"]) == tuple(r["intl"]) else 1] += 1
    trusted = {p for p, (a, d) in agree.items() if a + d >= 15 and a / (a + d) >= 0.9}
    kept = dropped = from_list = 0
    for r in recs:
        cl = caps_lists.get(r["qid"])
        ended = cl and not cl["open"] and cl["last"] and cl["last"] <= 2024
        if "intl" in r:
            if ended and (cl["caps"], cl["goals"]) == tuple(r["intl"]):
                kept += 1
                continue
            del r["intl"]
            dropped += 1
        if ended and cl["page"] in trusted and cl["last"] <= 2023 and r["born"] <= 1990:
            r["intl"] = (cl["caps"], cl["goals"])
            from_list += 1
    print(f"caps/goals: {kept} confirmed by Wikipedia's lists, {dropped} Wikidata numbers left out, "
          f"{from_list} taken from the lists")
    hand = hand_players()
    hand_keys = {}
    for h in hand:
        for n in [h["name"]] + h["aliases"]:
            hand_keys[norm(n)] = h["name"]
    born_for_hand = {}
    chosen = []
    seen = {}
    for r in sorted(recs, key=lambda r: -r["sl"]):
        k = norm(r["name"])
        if k in hand_keys:
            h = hand_keys[k]
            hp = next(x for x in hand if x["name"] == h)
            # Same person if same nation (protects against namesakes).
            if hp["nation"] == r["nation"] and h not in born_for_hand:
                born_for_hand[h] = r["born"]
            continue
        if not wanted(r, always, named, recent):
            continue
        if k in seen:  # two players with the same name: keep the famous one
            continue
        seen[k] = True
        chosen.append(r)
    # Some hand-written players have Wikidata names that differ ("Ronaldo").
    MANUAL_SAME = {"Ronaldo Nazário": "Ronaldo", "Xavi Hernández": "Xavi", "Raúl González": "Raúl",
                   "Alisson Becker": "Alisson", "Rodri": "Rodri", "Emiliano Martínez": "Emiliano Martínez"}
    drop = {norm(v) for v in MANUAL_SAME.values()}
    # Hand-written players Wikidata could not match by name and nation.
    born_for_hand.update({"Lionel Messi": 1987, "Sergio Ramos": 1986, "Robbie Fowler": 1975, "Pedri": 2002})
    chosen = [r for r in chosen if norm(r["name"]) not in drop]

    # clubs ------------------------------------------------------------------
    # Two Wikidata clubs can end up with names that differ only in spelling
    # ("Al Ain" / "Al-Ain"). Same country: same name. Otherwise add the country.
    def club_key(c):
        return norm(c)

    seen_club = {}  # key -> (name, country)
    rename = {}
    for r in sorted(recs, key=lambda r: -r["sl"]):
        for c in r["clubs"]:
            ctry = r["clubInfo"][c]["country"]
            k = club_key(c)
            if k not in seen_club:
                seen_club[k] = (c, ctry)
            elif seen_club[k][0] != c or seen_club[k][1] != ctry:
                rename[(c, ctry)] = seen_club[k][0] if seen_club[k][1] == ctry else f"{c} ({ctry})"
    for r in recs:
        new = []
        info = {}
        for c in r["clubs"]:
            ctry = r["clubInfo"][c]["country"]
            n = rename.get((c, ctry), c)
            if n not in new:
                new.append(n)
                info[n] = dict(r["clubInfo"][c], country=ctry)
        r["clubs"], r["clubInfo"] = new, info

    club_country = {}
    for r in chosen:
        for c in r["clubs"]:
            ctry = r["clubInfo"][c]["country"]
            if ctry and c not in club_country:
                club_country[c] = ctry
    for r in recs:  # countries for clubs of hand-written players too
        for c, info in r["clubInfo"].items():
            if info["country"] and c not in club_country:
                club_country[c] = info["country"]

    chosen.sort(key=lambda r: (r["nation"], r["name"]))
    fetched = raw["fetched"]
    header = [
        "--!strict",
        "--[[",
        "\tGENERATED FILE: do not edit by hand. Made by tools/wikidata/build_players.py",
        f"\tfrom Wikidata (https://www.wikidata.org, CC0), downloaded {fetched}.",
        "",
        "\tTo fix a player, add them to Players.luau instead: hand-written",
        "\tplayers there always win over this list.",
        "",
        "\tclubs: senior clubs from Wikidata, loans included, youth and B teams left out.",
        "\tintl:  caps and goals, only for players whose national-team career is over",
        "\t       and whose numbers match their English Wikipedia page.",
        "\tborn:  birth year. fame: from how many Wikipedia language editions have an",
        "\t       article on the player (1 = most), one step less known if they never",
        "\t       played in a big league.",
        "]]",
        "",
    ]
    rows = []
    for r in chosen:
        parts = [f"name = {lua_str(r['name'])}", f"nation = {lua_str(r['nation'])}", f'pos = "{r["pos"]}"',
                 f"born = {r['born']}", "clubs = { " + ", ".join(lua_str(c) for c in r["clubs"]) + " }"]
        if "intl" in r:
            parts.append(f"intl = {{ caps = {r['intl'][0]}, goals = {r['intl'][1]} }}")
        # Players who never played in a league most fans follow are one step
        # less known than their Wikipedia count suggests.
        countries = {r["clubInfo"][c]["country"] for c in r["clubs"]}
        f = fame(r["sl"]) + (0 if countries & BIG_COUNTRIES else 1)
        parts.append(f"fame = {min(f, 5)}")
        parts.append(f'wd = "{r["qid"]}"')
        rows.append("\t{ " + ", ".join(parts) + " },")
    # Roblox Studio struggles with very long scripts, so the list is cut into
    # parts of about 150 KB each.
    chunks, cur, size = [], [], 0
    for row in rows:
        if size + len(row) > 150_000 and cur:
            chunks.append(cur)
            cur, size = [], 0
        cur.append(row)
        size += len(row) + 1
    if cur:
        chunks.append(cur)
    for old in os.listdir(DATA):
        if re.match(r"WikidataPlayers_\d+\.luau$", old):
            os.remove(os.path.join(DATA, old))
    for n, chunk in enumerate(chunks, 1):
        body = header + ["return {"] + chunk + ["}", ""]
        open(os.path.join(DATA, f"WikidataPlayers_{n}.luau"), "w", encoding="utf-8").write("\n".join(body))
    lines = header + [f'local SOURCE = "Wikidata, downloaded {fetched}"', "", "local parts = {"]
    for n in range(1, len(chunks) + 1):
        lines.append(f"\tif script then require(script.Parent.WikidataPlayers_{n}) "
                     f'else require("./WikidataPlayers_{n}"),')
    lines += ["}", "", "local players = {}", "for _, part in parts do", "\tfor _, p in part do",
              "\t\ttable.insert(players, p)", "\tend", "end", "",
              "-- Birth years for the hand-written players in Players.luau.", "local bornByName = {"]
    for h, b in sorted(born_for_hand.items()):
        lines.append(f"\t[{lua_str(h)}] = {b},")
    lines += ["}", "", "return {", "\tsource = SOURCE,", "\tplayers = players,", "\tbornByName = bornByName,", "}", ""]
    open(os.path.join(DATA, "WikidataPlayers.luau"), "w", encoding="utf-8").write("\n".join(lines))

    # Clubs of hand-written players that Wikidata did not give a country for.
    from clubnames import HAND_COUNTRIES  # noqa: E402
    for c, ctry in HAND_COUNTRIES.items():
        club_country.setdefault(c, ctry)
    missing = sorted({c for h in hand for c in h["clubs"] if c not in club_country})
    clines = [
        "--!strict",
        "--[[",
        "\tGENERATED FILE: made by tools/wikidata/build_players.py.",
        "\tWhich country each club plays in. Used for clues like",
        '\t"Name a player who has played in Italy". Every club in the player',
        "\tlists must be here (the tests check), which also catches typos.",
        "\tTo add a club by hand, add it to HAND_COUNTRIES in tools/wikidata/clubnames.py.",
        "]]",
        "",
        "local countries: { [string]: string } = {",
    ]
    for c in sorted(club_country):
        clines.append(f"\t[{lua_str(c)}] = {lua_str(club_country[c])},")
    clines += ["}", "", "return countries", ""]
    open(os.path.join(DATA, "Clubs.luau"), "w", encoding="utf-8").write("\n".join(clines))

    print(f"{len(chosen)} players written, {len(born_for_hand)}/{len(hand)} hand players matched")
    print("hand players not matched:", [h["name"] for h in hand if h["name"] not in born_for_hand])
    print("hand clubs with no country:", missing)


if __name__ == "__main__":
    {"fetch": fetch, "fetch-extra": fetch_extra, "fetch-recent": fetch_recent, "fetch-caps": fetch_caps,
     "build": build}[sys.argv[1] if len(sys.argv) > 1 else "build"]()
