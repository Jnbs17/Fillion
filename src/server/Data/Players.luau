--!strict
--[[
	Fillion player list.

	Where this comes from
	---------------------
	Two parts, joined at the bottom of this file:

	1. The hand-written list below (about 160 players). Compiled in December
	   2026 from Claude's football knowledge, with spot checks against news
	   reports. Players here always win: if a player is wrong in the big
	   list, copy them here and fix them.
	2. WikidataPlayers.luau: well over a thousand players made by
	   tools/wikidata/build_players.py from Wikidata (free to reuse). Don't
	   edit that file by hand; re-run the script to refresh it.

	Also joined in here: Clubs.luau (which country each club plays in) and
	SeasonStats.luau (this season's numbers, a dated snapshot).

	What each field means
	---------------------
	name      Full name shown in the game.
	aliases   Other names a player is commonly typed as (optional).
	          The surname and "van Dijk"-style endings are added automatically.
	nation    Senior national team.
	pos       "GK", "DEF", "MID" or "FWD" (main position across the career).
	clubs     Senior clubs the player has PLAYED for, loans included.
	          "Has played for" never stops being true, so this stays correct
	          for current players too. Moves after the 2025 summer window may
	          be missing.
	intl      { caps, goals } ONLY for players whose international career is
	          over (as of mid-2026). These numbers can no longer change, which
	          is why the stat questions only use them.
	ballonDor Years the player won the Ballon d'Or (optional).
	worldCup  Years the player was in a World Cup winning squad, up to 2022.
	born      Birth year (optional; filled in from Wikidata for this list).
	fame      How well known the player is, 1 to 5 (optional, see FAME below):
	          1 = household name, 3 = known to most fans, 5 = deep cut.
	          It decides how rare (and so how valuable) an answer is.

	How to add a player: copy one line, change the values, save. Club and
	nation names must be spelled exactly like the others in this file, or
	they will count as a different club. Run the tests (see README) after.
]]

export type Intl = { caps: number, goals: number }

export type PlayerRecord = {
	name: string,
	aliases: { string }?,
	nation: string,
	pos: string,
	clubs: { string },
	intl: Intl?,
	ballonDor: { number }?,
	worldCup: { number }?,
	fame: number?,
	born: number?,
	wd: string?, -- Wikidata id, e.g. "Q11571" (generated players only)
	-- Filled in when the list loads, not written by hand:
	countries: { string }?, -- countries the player's clubs play in
	season: SeasonLine?, -- this season's stats, if in SeasonStats.luau
}

export type SeasonLine = {
	apps: number?,
	goals: number?,
	cleanSheets: number?,
	rating: number?,
}

local DATA_VERSION = "2026-12-15"

-- Roblox finds the other data modules next to this one; the command-line
-- test runner finds them by file path.
local Generated = if script then require(script.Parent.WikidataPlayers) else require("./WikidataPlayers")
local ClubCountries = if script then require(script.Parent.Clubs) else require("./Clubs")
local SeasonStats = if script then require(script.Parent.SeasonStats) else require("./SeasonStats")
local SeasonRatings = if script then require(script.Parent.SeasonRatings) else require("./SeasonRatings")

local players: { PlayerRecord } = {
	-- ENGLAND --------------------------------------------------------------
	{ name = "Wayne Rooney", nation = "England", pos = "FWD", clubs = { "Everton", "Manchester United", "DC United", "Derby County" }, intl = { caps = 120, goals = 53 } },
	{ name = "Alan Shearer", nation = "England", pos = "FWD", clubs = { "Southampton", "Blackburn Rovers", "Newcastle United" }, intl = { caps = 63, goals = 30 } },
	{ name = "Gary Lineker", nation = "England", pos = "FWD", clubs = { "Leicester City", "Everton", "Barcelona", "Tottenham Hotspur", "Nagoya Grampus" }, intl = { caps = 80, goals = 48 } },
	{ name = "Michael Owen", nation = "England", pos = "FWD", clubs = { "Liverpool", "Real Madrid", "Newcastle United", "Manchester United", "Stoke City" }, intl = { caps = 89, goals = 40 }, ballonDor = { 2001 } },
	{ name = "Frank Lampard", nation = "England", pos = "MID", clubs = { "West Ham United", "Swansea City", "Chelsea", "Manchester City", "New York City FC" }, intl = { caps = 106, goals = 29 } },
	{ name = "Steven Gerrard", nation = "England", pos = "MID", clubs = { "Liverpool", "LA Galaxy" }, intl = { caps = 114, goals = 21 } },
	{ name = "David Beckham", nation = "England", pos = "MID", clubs = { "Manchester United", "Preston North End", "Real Madrid", "LA Galaxy", "AC Milan", "Paris Saint-Germain" }, intl = { caps = 115, goals = 17 } },
	{ name = "Paul Scholes", nation = "England", pos = "MID", clubs = { "Manchester United" }, intl = { caps = 66, goals = 14 } },
	{ name = "John Terry", nation = "England", pos = "DEF", clubs = { "Chelsea", "Nottingham Forest", "Aston Villa" }, intl = { caps = 78, goals = 6 } },
	{ name = "Rio Ferdinand", nation = "England", pos = "DEF", clubs = { "West Ham United", "Bournemouth", "Leeds United", "Manchester United", "Queens Park Rangers" }, intl = { caps = 81, goals = 3 } },
	{ name = "Ashley Cole", nation = "England", pos = "DEF", clubs = { "Arsenal", "Crystal Palace", "Chelsea", "Roma", "LA Galaxy", "Derby County" }, intl = { caps = 107, goals = 0 } },
	{ name = "Sol Campbell", nation = "England", pos = "DEF", clubs = { "Tottenham Hotspur", "Arsenal", "Portsmouth", "Notts County", "Newcastle United" }, intl = { caps = 73, goals = 1 } },
	{ name = "Gary Neville", nation = "England", pos = "DEF", clubs = { "Manchester United" }, intl = { caps = 85, goals = 0 } },
	{ name = "David Seaman", nation = "England", pos = "GK", clubs = { "Peterborough United", "Birmingham City", "Queens Park Rangers", "Arsenal", "Manchester City" }, intl = { caps = 75, goals = 0 } },
	{ name = "Joe Hart", nation = "England", pos = "GK", clubs = { "Shrewsbury Town", "Manchester City", "Birmingham City", "Torino", "West Ham United", "Burnley", "Tottenham Hotspur", "Celtic" }, intl = { caps = 75, goals = 0 } },
	{ name = "Peter Crouch", nation = "England", pos = "FWD", clubs = { "Queens Park Rangers", "Portsmouth", "Aston Villa", "Norwich City", "Southampton", "Liverpool", "Tottenham Hotspur", "Stoke City", "Burnley" }, intl = { caps = 42, goals = 22 } },
	{ name = "Jermain Defoe", nation = "England", pos = "FWD", clubs = { "West Ham United", "Bournemouth", "Tottenham Hotspur", "Portsmouth", "Toronto FC", "Sunderland", "Rangers" }, intl = { caps = 57, goals = 20 } },
	{ name = "Theo Walcott", nation = "England", pos = "FWD", clubs = { "Southampton", "Arsenal", "Everton" }, intl = { caps = 47, goals = 8 } },
	{ name = "Emile Heskey", nation = "England", pos = "FWD", clubs = { "Leicester City", "Liverpool", "Birmingham City", "Wigan Athletic", "Aston Villa", "Newcastle Jets", "Bolton Wanderers" }, intl = { caps = 62, goals = 7 } },
	{ name = "Robbie Fowler", nation = "England", pos = "FWD", clubs = { "Liverpool", "Leeds United", "Manchester City", "Cardiff City", "Blackburn Rovers", "Perth Glory" }, intl = { caps = 26, goals = 7 } },
	{ name = "Teddy Sheringham", nation = "England", pos = "FWD", clubs = { "Millwall", "Nottingham Forest", "Tottenham Hotspur", "Manchester United", "Portsmouth", "West Ham United", "Colchester United" }, intl = { caps = 51, goals = 11 } },
	{ name = "Gareth Barry", nation = "England", pos = "MID", clubs = { "Aston Villa", "Manchester City", "Everton", "West Bromwich Albion" }, intl = { caps = 53, goals = 3 } },
	{ name = "Harry Kane", nation = "England", pos = "FWD", clubs = { "Tottenham Hotspur", "Leyton Orient", "Millwall", "Norwich City", "Leicester City", "Bayern Munich" } },
	{ name = "Jude Bellingham", nation = "England", pos = "MID", clubs = { "Birmingham City", "Borussia Dortmund", "Real Madrid" } },
	{ name = "Bukayo Saka", nation = "England", pos = "FWD", clubs = { "Arsenal" } },
	{ name = "Phil Foden", nation = "England", pos = "MID", clubs = { "Manchester City" } },
	{ name = "Declan Rice", nation = "England", pos = "MID", clubs = { "West Ham United", "Arsenal" } },
	{ name = "Marcus Rashford", nation = "England", pos = "FWD", clubs = { "Manchester United", "Aston Villa", "Barcelona" } },
	{ name = "Raheem Sterling", nation = "England", pos = "FWD", clubs = { "Liverpool", "Manchester City", "Chelsea", "Arsenal" } },
	{ name = "Trent Alexander-Arnold", aliases = { "Trent" }, nation = "England", pos = "DEF", clubs = { "Liverpool", "Real Madrid" } },
	{ name = "Jack Grealish", nation = "England", pos = "MID", clubs = { "Aston Villa", "Notts County", "Manchester City", "Everton" } },
	{ name = "Jamie Vardy", nation = "England", pos = "FWD", clubs = { "Stocksbridge Park Steels", "Halifax Town", "Fleetwood Town", "Leicester City", "Cremonese" }, intl = { caps = 26, goals = 7 } },
	{ name = "Kyle Walker", nation = "England", pos = "DEF", clubs = { "Sheffield United", "Northampton Town", "Queens Park Rangers", "Aston Villa", "Tottenham Hotspur", "Manchester City", "AC Milan", "Burnley" } },

	-- FRANCE ---------------------------------------------------------------
	{ name = "Thierry Henry", nation = "France", pos = "FWD", clubs = { "Monaco", "Juventus", "Arsenal", "Barcelona", "New York Red Bulls" }, intl = { caps = 123, goals = 51 }, worldCup = { 1998 } },
	{ name = "Zinedine Zidane", aliases = { "Zizou" }, nation = "France", pos = "MID", clubs = { "Cannes", "Bordeaux", "Juventus", "Real Madrid" }, intl = { caps = 108, goals = 31 }, ballonDor = { 1998 }, worldCup = { 1998 } },
	{ name = "Patrick Vieira", nation = "France", pos = "MID", clubs = { "Cannes", "AC Milan", "Arsenal", "Juventus", "Inter Milan", "Manchester City" }, intl = { caps = 107, goals = 6 }, worldCup = { 1998 } },
	{ name = "Eric Cantona", nation = "France", pos = "FWD", clubs = { "Auxerre", "Marseille", "Bordeaux", "Montpellier", "Nimes", "Leeds United", "Manchester United" }, intl = { caps = 45, goals = 20 } },
	{ name = "Nicolas Anelka", nation = "France", pos = "FWD", clubs = { "Paris Saint-Germain", "Arsenal", "Real Madrid", "Liverpool", "Manchester City", "Fenerbahce", "Bolton Wanderers", "Chelsea", "Shanghai Shenhua", "Juventus", "West Bromwich Albion", "Mumbai City" }, intl = { caps = 69, goals = 14 } },
	{ name = "Franck Ribéry", nation = "France", pos = "MID", clubs = { "Boulogne", "Brest", "Metz", "Galatasaray", "Marseille", "Bayern Munich", "Fiorentina", "Salernitana" }, intl = { caps = 81, goals = 16 } },
	{ name = "Karim Benzema", nation = "France", pos = "FWD", clubs = { "Lyon", "Real Madrid", "Al Ittihad" }, intl = { caps = 97, goals = 37 }, ballonDor = { 2022 } },
	{ name = "Antoine Griezmann", nation = "France", pos = "FWD", clubs = { "Real Sociedad", "Atletico Madrid", "Barcelona" }, intl = { caps = 137, goals = 44 }, worldCup = { 2018 } },
	{ name = "Olivier Giroud", nation = "France", pos = "FWD", clubs = { "Grenoble", "Tours", "Montpellier", "Arsenal", "Chelsea", "AC Milan", "Los Angeles FC", "Lille" }, intl = { caps = 137, goals = 57 }, worldCup = { 2018 } },
	{ name = "Hugo Lloris", nation = "France", pos = "GK", clubs = { "Nice", "Lyon", "Tottenham Hotspur", "Los Angeles FC" }, intl = { caps = 145, goals = 0 }, worldCup = { 2018 } },
	{ name = "Raphaël Varane", nation = "France", pos = "DEF", clubs = { "Lens", "Real Madrid", "Manchester United", "Como" }, intl = { caps = 93, goals = 5 }, worldCup = { 2018 } },
	{ name = "Kylian Mbappé", nation = "France", pos = "FWD", clubs = { "Monaco", "Paris Saint-Germain", "Real Madrid" }, worldCup = { 2018 } },
	{ name = "Paul Pogba", nation = "France", pos = "MID", clubs = { "Manchester United", "Juventus", "Monaco" }, worldCup = { 2018 } },
	{ name = "N'Golo Kanté", nation = "France", pos = "MID", clubs = { "Boulogne", "Caen", "Leicester City", "Chelsea", "Al Ittihad" }, worldCup = { 2018 } },
	{ name = "Ousmane Dembélé", nation = "France", pos = "FWD", clubs = { "Rennes", "Borussia Dortmund", "Barcelona", "Paris Saint-Germain" }, ballonDor = { 2025 }, worldCup = { 2018 } },
	{ name = "William Saliba", nation = "France", pos = "DEF", clubs = { "Saint-Etienne", "Nice", "Marseille", "Arsenal" } },

	-- SPAIN ----------------------------------------------------------------
	{ name = "Andrés Iniesta", nation = "Spain", pos = "MID", clubs = { "Barcelona", "Vissel Kobe", "Emirates Club" }, intl = { caps = 131, goals = 13 }, worldCup = { 2010 } },
	{ name = "Xavi Hernández", aliases = { "Xavi" }, nation = "Spain", pos = "MID", clubs = { "Barcelona", "Al Sadd" }, intl = { caps = 133, goals = 13 }, worldCup = { 2010 } },
	{ name = "Iker Casillas", nation = "Spain", pos = "GK", clubs = { "Real Madrid", "Porto" }, intl = { caps = 167, goals = 0 }, worldCup = { 2010 } },
	{ name = "Sergio Ramos", nation = "Spain", pos = "DEF", clubs = { "Sevilla", "Real Madrid", "Paris Saint-Germain", "Monterrey" }, intl = { caps = 180, goals = 23 }, worldCup = { 2010 } },
	{ name = "Fernando Torres", nation = "Spain", pos = "FWD", clubs = { "Atletico Madrid", "Liverpool", "Chelsea", "AC Milan", "Sagan Tosu" }, intl = { caps = 110, goals = 38 }, worldCup = { 2010 } },
	{ name = "David Villa", nation = "Spain", pos = "FWD", clubs = { "Sporting Gijon", "Real Zaragoza", "Valencia", "Barcelona", "Atletico Madrid", "Melbourne City", "New York City FC", "Vissel Kobe" }, intl = { caps = 98, goals = 59 }, worldCup = { 2010 } },
	{ name = "Xabi Alonso", nation = "Spain", pos = "MID", clubs = { "Real Sociedad", "Eibar", "Liverpool", "Real Madrid", "Bayern Munich" }, intl = { caps = 114, goals = 16 }, worldCup = { 2010 } },
	{ name = "Cesc Fàbregas", nation = "Spain", pos = "MID", clubs = { "Arsenal", "Barcelona", "Chelsea", "Monaco", "Como" }, intl = { caps = 110, goals = 15 }, worldCup = { 2010 } },
	{ name = "Gerard Piqué", nation = "Spain", pos = "DEF", clubs = { "Manchester United", "Real Zaragoza", "Barcelona" }, intl = { caps = 102, goals = 5 }, worldCup = { 2010 } },
	{ name = "Carles Puyol", nation = "Spain", pos = "DEF", clubs = { "Barcelona" }, intl = { caps = 100, goals = 3 }, worldCup = { 2010 } },
	{ name = "Sergio Busquets", nation = "Spain", pos = "MID", clubs = { "Barcelona", "Inter Miami" }, intl = { caps = 143, goals = 2 }, worldCup = { 2010 } },
	{ name = "David Silva", nation = "Spain", pos = "MID", clubs = { "Valencia", "Eibar", "Celta Vigo", "Manchester City", "Real Sociedad" }, intl = { caps = 125, goals = 35 }, worldCup = { 2010 } },
	{ name = "Raúl González", aliases = { "Raul" }, nation = "Spain", pos = "FWD", clubs = { "Real Madrid", "Schalke", "Al Sadd", "New York Cosmos" }, intl = { caps = 102, goals = 44 } },
	{ name = "Lamine Yamal", nation = "Spain", pos = "FWD", clubs = { "Barcelona" } },
	{ name = "Pedri", nation = "Spain", pos = "MID", clubs = { "Las Palmas", "Barcelona" } },
	{ name = "Rodri", aliases = { "Rodrigo Hernández" }, nation = "Spain", pos = "MID", clubs = { "Villarreal", "Atletico Madrid", "Manchester City" }, ballonDor = { 2024 } },

	-- GERMANY --------------------------------------------------------------
	{ name = "Miroslav Klose", nation = "Germany", pos = "FWD", clubs = { "Kaiserslautern", "Werder Bremen", "Bayern Munich", "Lazio" }, intl = { caps = 137, goals = 71 }, worldCup = { 2014 } },
	{ name = "Thomas Müller", nation = "Germany", pos = "FWD", clubs = { "Bayern Munich", "Vancouver Whitecaps" }, intl = { caps = 131, goals = 45 }, worldCup = { 2014 } },
	{ name = "Manuel Neuer", nation = "Germany", pos = "GK", clubs = { "Schalke", "Bayern Munich" }, worldCup = { 2014 } }, -- came back for the 2026 World Cup (128 caps), so no stats
	{ name = "Toni Kroos", nation = "Germany", pos = "MID", clubs = { "Bayern Munich", "Bayer Leverkusen", "Real Madrid" }, intl = { caps = 114, goals = 17 }, worldCup = { 2014 } },
	{ name = "Philipp Lahm", nation = "Germany", pos = "DEF", clubs = { "Bayern Munich", "VfB Stuttgart" }, intl = { caps = 113, goals = 5 }, worldCup = { 2014 } },
	{ name = "Bastian Schweinsteiger", nation = "Germany", pos = "MID", clubs = { "Bayern Munich", "Manchester United", "Chicago Fire" }, intl = { caps = 121, goals = 24 }, worldCup = { 2014 } },
	{ name = "Mesut Özil", nation = "Germany", pos = "MID", clubs = { "Schalke", "Werder Bremen", "Real Madrid", "Arsenal", "Fenerbahce", "Istanbul Basaksehir" }, intl = { caps = 92, goals = 23 }, worldCup = { 2014 } },
	{ name = "Mats Hummels", nation = "Germany", pos = "DEF", clubs = { "Bayern Munich", "Borussia Dortmund", "Roma" }, intl = { caps = 78, goals = 5 }, worldCup = { 2014 } },
	{ name = "Michael Ballack", nation = "Germany", pos = "MID", clubs = { "Chemnitzer FC", "Kaiserslautern", "Bayer Leverkusen", "Bayern Munich", "Chelsea" }, intl = { caps = 98, goals = 42 } },
	{ name = "Jürgen Klinsmann", nation = "Germany", pos = "FWD", clubs = { "Stuttgarter Kickers", "VfB Stuttgart", "Inter Milan", "Monaco", "Tottenham Hotspur", "Bayern Munich", "Sampdoria" }, intl = { caps = 108, goals = 47 } },
	{ name = "Mario Götze", nation = "Germany", pos = "MID", clubs = { "Borussia Dortmund", "Bayern Munich", "PSV Eindhoven", "Eintracht Frankfurt" }, worldCup = { 2014 } },
	{ name = "Jamal Musiala", nation = "Germany", pos = "MID", clubs = { "Bayern Munich" } },
	{ name = "Florian Wirtz", nation = "Germany", pos = "MID", clubs = { "Bayer Leverkusen", "Liverpool" } },
	{ name = "İlkay Gündoğan", nation = "Germany", pos = "MID", clubs = { "Nurnberg", "Borussia Dortmund", "Manchester City", "Barcelona", "Galatasaray" } },

	-- ITALY ----------------------------------------------------------------
	{ name = "Andrea Pirlo", nation = "Italy", pos = "MID", clubs = { "Brescia", "Inter Milan", "Reggina", "AC Milan", "Juventus", "New York City FC" }, intl = { caps = 116, goals = 13 }, worldCup = { 2006 } },
	{ name = "Gianluigi Buffon", aliases = { "Gigi Buffon" }, nation = "Italy", pos = "GK", clubs = { "Parma", "Juventus", "Paris Saint-Germain" }, intl = { caps = 176, goals = 0 }, worldCup = { 2006 } },
	{ name = "Francesco Totti", nation = "Italy", pos = "FWD", clubs = { "Roma" }, intl = { caps = 58, goals = 9 }, worldCup = { 2006 } },
	{ name = "Alessandro Del Piero", nation = "Italy", pos = "FWD", clubs = { "Padova", "Juventus", "Sydney FC", "Delhi Dynamos" }, intl = { caps = 91, goals = 27 }, worldCup = { 2006 } },
	{ name = "Fabio Cannavaro", nation = "Italy", pos = "DEF", clubs = { "Napoli", "Parma", "Inter Milan", "Juventus", "Real Madrid", "Al Ahli" }, intl = { caps = 136, goals = 2 }, ballonDor = { 2006 }, worldCup = { 2006 } },
	{ name = "Paolo Maldini", nation = "Italy", pos = "DEF", clubs = { "AC Milan" }, intl = { caps = 126, goals = 7 } },
	{ name = "Roberto Baggio", nation = "Italy", pos = "FWD", clubs = { "Vicenza", "Fiorentina", "Juventus", "AC Milan", "Bologna", "Inter Milan", "Brescia" }, intl = { caps = 56, goals = 27 }, ballonDor = { 1993 } },
	{ name = "Giorgio Chiellini", nation = "Italy", pos = "DEF", clubs = { "Livorno", "Fiorentina", "Juventus", "Los Angeles FC" }, intl = { caps = 117, goals = 8 } },
	{ name = "Mario Balotelli", nation = "Italy", pos = "FWD", clubs = { "Inter Milan", "Manchester City", "AC Milan", "Liverpool", "Nice", "Marseille", "Brescia", "Monza", "Adana Demirspor", "Sion", "Genoa" } },
	{ name = "Gianluigi Donnarumma", nation = "Italy", pos = "GK", clubs = { "AC Milan", "Paris Saint-Germain", "Manchester City" } },

	-- PORTUGAL -------------------------------------------------------------
	{ name = "Cristiano Ronaldo", aliases = { "CR7", "Cristiano" }, nation = "Portugal", pos = "FWD", clubs = { "Sporting CP", "Manchester United", "Real Madrid", "Juventus", "Al Nassr" }, ballonDor = { 2008, 2013, 2014, 2016, 2017 } },
	{ name = "Luís Figo", nation = "Portugal", pos = "MID", clubs = { "Sporting CP", "Barcelona", "Real Madrid", "Inter Milan" }, intl = { caps = 127, goals = 32 }, ballonDor = { 2000 } },
	{ name = "Pepe", nation = "Portugal", pos = "DEF", clubs = { "Maritimo", "Porto", "Real Madrid", "Besiktas" }, intl = { caps = 141, goals = 8 } },
	{ name = "Bruno Fernandes", nation = "Portugal", pos = "MID", clubs = { "Novara", "Udinese", "Sampdoria", "Sporting CP", "Manchester United" } },
	{ name = "Bernardo Silva", nation = "Portugal", pos = "MID", clubs = { "Benfica", "Monaco", "Manchester City" } },
	{ name = "Rúben Dias", nation = "Portugal", pos = "DEF", clubs = { "Benfica", "Manchester City" } },
	{ name = "João Cancelo", nation = "Portugal", pos = "DEF", clubs = { "Benfica", "Valencia", "Inter Milan", "Juventus", "Manchester City", "Bayern Munich", "Barcelona", "Al Hilal" } },

	-- ARGENTINA ------------------------------------------------------------
	{ name = "Lionel Messi", aliases = { "Leo Messi" }, nation = "Argentina", pos = "FWD", clubs = { "Barcelona", "Paris Saint-Germain", "Inter Miami" }, ballonDor = { 2009, 2010, 2011, 2012, 2015, 2019, 2021, 2023 }, worldCup = { 2022 } },
	{ name = "Diego Maradona", nation = "Argentina", pos = "MID", clubs = { "Argentinos Juniors", "Boca Juniors", "Barcelona", "Napoli", "Sevilla", "Newell's Old Boys" }, intl = { caps = 91, goals = 34 }, worldCup = { 1986 } },
	{ name = "Gabriel Batistuta", nation = "Argentina", pos = "FWD", clubs = { "Newell's Old Boys", "River Plate", "Boca Juniors", "Fiorentina", "Roma", "Inter Milan", "Al-Arabi" } },
	{ name = "Ángel Di María", nation = "Argentina", pos = "MID", clubs = { "Rosario Central", "Benfica", "Real Madrid", "Manchester United", "Paris Saint-Germain", "Juventus" }, intl = { caps = 145, goals = 31 }, worldCup = { 2022 } },
	{ name = "Sergio Agüero", aliases = { "Kun Aguero" }, nation = "Argentina", pos = "FWD", clubs = { "Independiente", "Atletico Madrid", "Manchester City", "Barcelona" }, intl = { caps = 101, goals = 41 } },
	{ name = "Carlos Tevez", nation = "Argentina", pos = "FWD", clubs = { "Boca Juniors", "Corinthians", "West Ham United", "Manchester United", "Manchester City", "Juventus", "Shanghai Shenhua" }, intl = { caps = 76, goals = 13 } },
	{ name = "Javier Mascherano", nation = "Argentina", pos = "MID", clubs = { "River Plate", "Corinthians", "West Ham United", "Liverpool", "Barcelona", "Hebei China Fortune", "Estudiantes" }, intl = { caps = 147, goals = 3 } },
	{ name = "Gonzalo Higuaín", nation = "Argentina", pos = "FWD", clubs = { "River Plate", "Real Madrid", "Napoli", "Juventus", "AC Milan", "Chelsea", "Inter Miami" }, intl = { caps = 75, goals = 31 } },
	{ name = "Emiliano Martínez", aliases = { "Dibu Martinez" }, nation = "Argentina", pos = "GK", clubs = { "Arsenal", "Oxford United", "Sheffield Wednesday", "Wolverhampton Wanderers", "Getafe", "Reading", "Aston Villa" }, worldCup = { 2022 } },
	{ name = "Julián Álvarez", nation = "Argentina", pos = "FWD", clubs = { "River Plate", "Manchester City", "Atletico Madrid" }, worldCup = { 2022 } },
	{ name = "Enzo Fernández", nation = "Argentina", pos = "MID", clubs = { "River Plate", "Defensa y Justicia", "Benfica", "Chelsea" }, worldCup = { 2022 } },
	{ name = "Alexis Mac Allister", nation = "Argentina", pos = "MID", clubs = { "Argentinos Juniors", "Boca Juniors", "Brighton & Hove Albion", "Liverpool" }, worldCup = { 2022 } },
	{ name = "Lautaro Martínez", nation = "Argentina", pos = "FWD", clubs = { "Racing Club", "Inter Milan" }, worldCup = { 2022 } },

	-- BRAZIL ---------------------------------------------------------------
	{ name = "Pelé", nation = "Brazil", pos = "FWD", clubs = { "Santos", "New York Cosmos" }, intl = { caps = 92, goals = 77 }, worldCup = { 1958, 1962, 1970 } },
	{ name = "Ronaldo Nazário", aliases = { "R9", "Ronaldo" }, nation = "Brazil", pos = "FWD", clubs = { "Cruzeiro", "PSV Eindhoven", "Barcelona", "Inter Milan", "Real Madrid", "AC Milan", "Corinthians" }, intl = { caps = 98, goals = 62 }, ballonDor = { 1997, 2002 }, worldCup = { 1994, 2002 } },
	{ name = "Ronaldinho", nation = "Brazil", pos = "MID", clubs = { "Gremio", "Paris Saint-Germain", "Barcelona", "AC Milan", "Flamengo", "Atletico Mineiro", "Queretaro", "Fluminense" }, intl = { caps = 97, goals = 33 }, ballonDor = { 2005 }, worldCup = { 2002 } },
	{ name = "Kaká", nation = "Brazil", pos = "MID", clubs = { "Sao Paulo", "AC Milan", "Real Madrid", "Orlando City" }, intl = { caps = 92, goals = 29 }, ballonDor = { 2007 }, worldCup = { 2002 } },
	{ name = "Rivaldo", nation = "Brazil", pos = "MID", clubs = { "Santa Cruz", "Mogi Mirim", "Corinthians", "Palmeiras", "Deportivo La Coruna", "Barcelona", "AC Milan", "Olympiacos", "AEK Athens" }, ballonDor = { 1999 }, worldCup = { 2002 } },
	{ name = "Roberto Carlos", nation = "Brazil", pos = "DEF", clubs = { "Uniao Sao Joao", "Palmeiras", "Inter Milan", "Real Madrid", "Fenerbahce", "Corinthians", "Anzhi Makhachkala" }, intl = { caps = 125, goals = 11 }, worldCup = { 2002 } },
	{ name = "Cafu", nation = "Brazil", pos = "DEF", clubs = { "Sao Paulo", "Real Zaragoza", "Juventude", "Palmeiras", "Roma", "AC Milan" }, intl = { caps = 142, goals = 5 }, worldCup = { 1994, 2002 } },
	{ name = "Neymar", aliases = { "Neymar Jr" }, nation = "Brazil", pos = "FWD", clubs = { "Santos", "Barcelona", "Paris Saint-Germain", "Al Hilal" } },
	{ name = "Vinícius Júnior", aliases = { "Vinicius", "Vini Jr" }, nation = "Brazil", pos = "FWD", clubs = { "Flamengo", "Real Madrid" } },
	{ name = "Casemiro", nation = "Brazil", pos = "MID", clubs = { "Sao Paulo", "Real Madrid", "Porto", "Manchester United" } },
	{ name = "Alisson Becker", aliases = { "Alisson" }, nation = "Brazil", pos = "GK", clubs = { "Internacional", "Roma", "Liverpool" } },
	{ name = "Roberto Firmino", nation = "Brazil", pos = "FWD", clubs = { "Figueirense", "Hoffenheim", "Liverpool", "Al Ahli" } },
	{ name = "Philippe Coutinho", nation = "Brazil", pos = "MID", clubs = { "Vasco da Gama", "Inter Milan", "Espanyol", "Liverpool", "Barcelona", "Bayern Munich", "Aston Villa", "Al-Duhail" } },

	-- NETHERLANDS ----------------------------------------------------------
	{ name = "Johan Cruyff", nation = "Netherlands", pos = "FWD", clubs = { "Ajax", "Barcelona", "Los Angeles Aztecs", "Washington Diplomats", "Levante", "Feyenoord" }, intl = { caps = 48, goals = 33 }, ballonDor = { 1971, 1973, 1974 } },
	{ name = "Marco van Basten", nation = "Netherlands", pos = "FWD", clubs = { "Ajax", "AC Milan" }, intl = { caps = 58, goals = 24 }, ballonDor = { 1988, 1989, 1992 } },
	{ name = "Dennis Bergkamp", nation = "Netherlands", pos = "FWD", clubs = { "Ajax", "Inter Milan", "Arsenal" }, intl = { caps = 79, goals = 37 } },
	{ name = "Robin van Persie", aliases = { "RVP" }, nation = "Netherlands", pos = "FWD", clubs = { "Feyenoord", "Arsenal", "Manchester United", "Fenerbahce" }, intl = { caps = 102, goals = 50 } },
	{ name = "Arjen Robben", nation = "Netherlands", pos = "FWD", clubs = { "Groningen", "PSV Eindhoven", "Chelsea", "Real Madrid", "Bayern Munich" }, intl = { caps = 96, goals = 37 } },
	{ name = "Ruud van Nistelrooy", nation = "Netherlands", pos = "FWD", clubs = { "Den Bosch", "Heerenveen", "PSV Eindhoven", "Manchester United", "Real Madrid", "Hamburg", "Malaga" }, intl = { caps = 70, goals = 35 } },
	{ name = "Wesley Sneijder", nation = "Netherlands", pos = "MID", clubs = { "Ajax", "Real Madrid", "Inter Milan", "Galatasaray", "Nice", "Al-Gharafa" }, intl = { caps = 134, goals = 31 } },
	{ name = "Edwin van der Sar", nation = "Netherlands", pos = "GK", clubs = { "Ajax", "Juventus", "Fulham", "Manchester United" }, intl = { caps = 130, goals = 0 } },
	{ name = "Virgil van Dijk", nation = "Netherlands", pos = "DEF", clubs = { "Groningen", "Celtic", "Southampton", "Liverpool" } },
	{ name = "Frenkie de Jong", nation = "Netherlands", pos = "MID", clubs = { "Willem II", "Ajax", "Barcelona" } },

	-- BELGIUM --------------------------------------------------------------
	{ name = "Eden Hazard", nation = "Belgium", pos = "FWD", clubs = { "Lille", "Chelsea", "Real Madrid" }, intl = { caps = 126, goals = 33 } },
	{ name = "Vincent Kompany", nation = "Belgium", pos = "DEF", clubs = { "Anderlecht", "Hamburg", "Manchester City" }, intl = { caps = 89, goals = 4 } },
	{ name = "Kevin De Bruyne", aliases = { "KDB" }, nation = "Belgium", pos = "MID", clubs = { "Genk", "Chelsea", "Werder Bremen", "Wolfsburg", "Manchester City", "Napoli" } },
	{ name = "Romelu Lukaku", nation = "Belgium", pos = "FWD", clubs = { "Anderlecht", "Chelsea", "West Bromwich Albion", "Everton", "Manchester United", "Inter Milan", "Roma", "Napoli" } },
	{ name = "Thibaut Courtois", nation = "Belgium", pos = "GK", clubs = { "Genk", "Chelsea", "Atletico Madrid", "Real Madrid" } },

	-- REST OF THE WORLD ----------------------------------------------------
	{ name = "Mohamed Salah", aliases = { "Mo Salah" }, nation = "Egypt", pos = "FWD", clubs = { "Al Mokawloon", "Basel", "Chelsea", "Fiorentina", "Roma", "Liverpool" } },
	{ name = "Erling Haaland", nation = "Norway", pos = "FWD", clubs = { "Bryne", "Molde", "Red Bull Salzburg", "Borussia Dortmund", "Manchester City" } },
	{ name = "Martin Ødegaard", nation = "Norway", pos = "MID", clubs = { "Stromsgodset", "Real Madrid", "Heerenveen", "Vitesse", "Real Sociedad", "Arsenal" } },
	{ name = "Robert Lewandowski", nation = "Poland", pos = "FWD", clubs = { "Znicz Pruszkow", "Lech Poznan", "Borussia Dortmund", "Bayern Munich", "Barcelona" } },
	{ name = "Luka Modrić", nation = "Croatia", pos = "MID", clubs = { "Dinamo Zagreb", "Zrinjski Mostar", "Inter Zapresic", "Tottenham Hotspur", "Real Madrid", "AC Milan" }, ballonDor = { 2018 } },
	{ name = "Ivan Rakitić", nation = "Croatia", pos = "MID", clubs = { "Basel", "Schalke", "Sevilla", "Barcelona", "Al-Shabab", "Hajduk Split" }, intl = { caps = 106, goals = 15 } },
	{ name = "Zlatan Ibrahimović", aliases = { "Zlatan" }, nation = "Sweden", pos = "FWD", clubs = { "Malmo", "Ajax", "Juventus", "Inter Milan", "Barcelona", "AC Milan", "Paris Saint-Germain", "Manchester United", "LA Galaxy" }, intl = { caps = 122, goals = 62 } },
	{ name = "Son Heung-min", aliases = { "Sonny", "Son" }, nation = "South Korea", pos = "FWD", clubs = { "Hamburg", "Bayer Leverkusen", "Tottenham Hotspur", "Los Angeles FC" } },
	{ name = "Didier Drogba", nation = "Ivory Coast", pos = "FWD", clubs = { "Le Mans", "Guingamp", "Marseille", "Chelsea", "Shanghai Shenhua", "Galatasaray", "Montreal Impact", "Phoenix Rising" }, intl = { caps = 105, goals = 65 } },
	{ name = "Samuel Eto'o", nation = "Cameroon", pos = "FWD", clubs = { "Real Madrid", "Leganes", "Espanyol", "Mallorca", "Barcelona", "Inter Milan", "Anzhi Makhachkala", "Chelsea", "Everton", "Sampdoria", "Antalyaspor", "Konyaspor", "Qatar SC" }, intl = { caps = 118, goals = 56 } },
	{ name = "George Weah", nation = "Liberia", pos = "FWD", clubs = { "Monaco", "Paris Saint-Germain", "AC Milan", "Chelsea", "Manchester City", "Marseille" }, ballonDor = { 1995 } },
	{ name = "Ryan Giggs", nation = "Wales", pos = "MID", clubs = { "Manchester United" }, intl = { caps = 64, goals = 12 } },
	{ name = "Gareth Bale", nation = "Wales", pos = "FWD", clubs = { "Southampton", "Tottenham Hotspur", "Real Madrid", "Los Angeles FC" }, intl = { caps = 111, goals = 41 } },
	{ name = "Luis Suárez", nation = "Uruguay", pos = "FWD", clubs = { "Nacional", "Groningen", "Ajax", "Liverpool", "Barcelona", "Atletico Madrid", "Gremio", "Inter Miami" }, intl = { caps = 143, goals = 69 } },
	{ name = "Edinson Cavani", nation = "Uruguay", pos = "FWD", clubs = { "Danubio", "Palermo", "Napoli", "Paris Saint-Germain", "Manchester United", "Valencia", "Boca Juniors" }, intl = { caps = 136, goals = 58 } },
	{ name = "Andriy Shevchenko", nation = "Ukraine", pos = "FWD", clubs = { "Dynamo Kyiv", "AC Milan", "Chelsea" }, intl = { caps = 111, goals = 48 }, ballonDor = { 2004 } },
	{ name = "Roy Keane", nation = "Republic of Ireland", pos = "MID", clubs = { "Cobh Ramblers", "Nottingham Forest", "Manchester United", "Celtic" }, intl = { caps = 67, goals = 9 } },
	{ name = "Robbie Keane", nation = "Republic of Ireland", pos = "FWD", clubs = { "Wolverhampton Wanderers", "Coventry City", "Inter Milan", "Leeds United", "Tottenham Hotspur", "Liverpool", "Celtic", "West Ham United", "LA Galaxy", "Aston Villa", "ATK" }, intl = { caps = 146, goals = 68 } },
	{ name = "Kenny Dalglish", aliases = { "King Kenny" }, nation = "Scotland", pos = "FWD", clubs = { "Celtic", "Liverpool" }, intl = { caps = 102, goals = 30 } },
	{ name = "Petr Čech", nation = "Czech Republic", pos = "GK", clubs = { "Chmel Blsany", "Sparta Prague", "Rennes", "Chelsea", "Arsenal" }, intl = { caps = 124, goals = 0 } },
	{ name = "Peter Schmeichel", nation = "Denmark", pos = "GK", clubs = { "Hvidovre", "Brondby", "Manchester United", "Sporting CP", "Aston Villa", "Manchester City" }, intl = { caps = 129, goals = 1 } },
	{ name = "Christian Pulisic", nation = "United States", pos = "FWD", clubs = { "Borussia Dortmund", "Chelsea", "AC Milan" } },
	{ name = "Achraf Hakimi", nation = "Morocco", pos = "DEF", clubs = { "Real Madrid", "Borussia Dortmund", "Inter Milan", "Paris Saint-Germain" } },
	{ name = "Sadio Mané", nation = "Senegal", pos = "FWD", clubs = { "Metz", "Red Bull Salzburg", "Southampton", "Liverpool", "Bayern Munich", "Al Nassr" } },
	{ name = "Alexis Sánchez", nation = "Chile", pos = "FWD", clubs = { "Cobreloa", "Udinese", "Colo-Colo", "River Plate", "Barcelona", "Arsenal", "Manchester United", "Inter Milan", "Marseille", "Sevilla" } },

	-- CURRENT PREMIER LEAGUE PLAYERS that Wikidata has no position or clubs
	-- for (needed by SeasonStats.luau). Checked against Wikipedia, Dec 2026.
	{ name = "Nicolas Jackson", nation = "Senegal", pos = "FWD", born = 2001, clubs = { "Mirandes", "Villarreal", "Chelsea", "Bayern Munich", "Aston Villa" }, fame = 3 },
	{ name = "Thierno Barry", nation = "France", pos = "FWD", born = 2002, clubs = { "Beveren", "Basel", "Villarreal", "Everton" }, fame = 4 },
	{ name = "Alysson", nation = "Brazil", pos = "FWD", born = 2006, clubs = { "Gremio", "Aston Villa" }, fame = 5 },
	{ name = "Bart Verbruggen", nation = "Netherlands", pos = "GK", born = 2002, clubs = { "Anderlecht", "Brighton & Hove Albion" }, fame = 4 },
}

--[[
	FAME: how well known each player is (1 = household name ... 5 = deep cut).
	A player missing from this table counts as 3. This only sets how rare an
	answer is; it never decides whether an answer is right.
]]
local FAME: { [string]: number } = {
	-- 1
	["Cristiano Ronaldo"] = 1,
	["David Beckham"] = 1,
	["Diego Maradona"] = 1,
	["Erling Haaland"] = 1,
	["Harry Kane"] = 1,
	["Johan Cruyff"] = 1,
	["Jude Bellingham"] = 1,
	["Kaká"] = 1,
	["Kevin De Bruyne"] = 1,
	["Kylian Mbappé"] = 1,
	["Lamine Yamal"] = 1,
	["Lionel Messi"] = 1,
	["Luis Suárez"] = 1,
	["Luka Modrić"] = 1,
	["Mohamed Salah"] = 1,
	["Neymar"] = 1,
	["Pelé"] = 1,
	["Robert Lewandowski"] = 1,
	["Ronaldinho"] = 1,
	["Ronaldo Nazário"] = 1,
	["Thierry Henry"] = 1,
	["Vinícius Júnior"] = 1,
	["Wayne Rooney"] = 1,
	["Zinedine Zidane"] = 1,
	["Zlatan Ibrahimović"] = 1,
	-- 2
	["Alan Shearer"] = 2,
	["Alessandro Del Piero"] = 2,
	["Andrea Pirlo"] = 2,
	["Andriy Shevchenko"] = 2,
	["Andrés Iniesta"] = 2,
	["Antoine Griezmann"] = 2,
	["Arjen Robben"] = 2,
	["Bruno Fernandes"] = 2,
	["Bukayo Saka"] = 2,
	["Cafu"] = 2,
	["Casemiro"] = 2,
	["Cesc Fàbregas"] = 2,
	["Declan Rice"] = 2,
	["Dennis Bergkamp"] = 2,
	["Didier Drogba"] = 2,
	["Eden Hazard"] = 2,
	["Edinson Cavani"] = 2,
	["Eric Cantona"] = 2,
	["Fabio Cannavaro"] = 2,
	["Fernando Torres"] = 2,
	["Florian Wirtz"] = 2,
	["Francesco Totti"] = 2,
	["Frank Lampard"] = 2,
	["Gareth Bale"] = 2,
	["Gary Lineker"] = 2,
	["Gerard Piqué"] = 2,
	["Gianluigi Buffon"] = 2,
	["Iker Casillas"] = 2,
	["Jack Grealish"] = 2,
	["Jamal Musiala"] = 2,
	["John Terry"] = 2,
	["Julián Álvarez"] = 2,
	["Karim Benzema"] = 2,
	["Luís Figo"] = 2,
	["Manuel Neuer"] = 2,
	["Marco van Basten"] = 2,
	["Marcus Rashford"] = 2,
	["Martin Ødegaard"] = 2,
	["Michael Owen"] = 2,
	["N'Golo Kanté"] = 2,
	["Olivier Giroud"] = 2,
	["Ousmane Dembélé"] = 2,
	["Paolo Maldini"] = 2,
	["Patrick Vieira"] = 2,
	["Paul Pogba"] = 2,
	["Paul Scholes"] = 2,
	["Pedri"] = 2,
	["Peter Schmeichel"] = 2,
	["Phil Foden"] = 2,
	["Raheem Sterling"] = 2,
	["Rio Ferdinand"] = 2,
	["Rivaldo"] = 2,
	["Roberto Baggio"] = 2,
	["Roberto Carlos"] = 2,
	["Robin van Persie"] = 2,
	["Rodri"] = 2,
	["Romelu Lukaku"] = 2,
	["Ryan Giggs"] = 2,
	["Samuel Eto'o"] = 2,
	["Sergio Agüero"] = 2,
	["Sergio Ramos"] = 2,
	["Son Heung-min"] = 2,
	["Steven Gerrard"] = 2,
	["Thibaut Courtois"] = 2,
	["Thomas Müller"] = 2,
	["Toni Kroos"] = 2,
	["Trent Alexander-Arnold"] = 2,
	["Virgil van Dijk"] = 2,
	["Xabi Alonso"] = 2,
	["Xavi Hernández"] = 2,
	["Ángel Di María"] = 2,
	-- 3
	["Achraf Hakimi"] = 3,
	["Alexis Sánchez"] = 3,
	["Alisson Becker"] = 3,
	["Ashley Cole"] = 3,
	["Bastian Schweinsteiger"] = 3,
	["Bernardo Silva"] = 3,
	["Carles Puyol"] = 3,
	["Carlos Tevez"] = 3,
	["Christian Pulisic"] = 3,
	["David Seaman"] = 3,
	["David Silva"] = 3,
	["David Villa"] = 3,
	["Edwin van der Sar"] = 3,
	["Emiliano Martínez"] = 3,
	["Franck Ribéry"] = 3,
	["Frenkie de Jong"] = 3,
	["Gabriel Batistuta"] = 3,
	["Gary Neville"] = 3,
	["George Weah"] = 3,
	["Gianluigi Donnarumma"] = 3,
	["Giorgio Chiellini"] = 3,
	["Hugo Lloris"] = 3,
	["Jamie Vardy"] = 3,
	["Jermain Defoe"] = 3,
	["Joe Hart"] = 3,
	["Kenny Dalglish"] = 3,
	["Lautaro Martínez"] = 3,
	["Mario Balotelli"] = 3,
	["Mario Götze"] = 3,
	["Mesut Özil"] = 3,
	["Miroslav Klose"] = 3,
	["Nicolas Anelka"] = 3,
	["Pepe"] = 3,
	["Peter Crouch"] = 3,
	["Petr Čech"] = 3,
	["Philipp Lahm"] = 3,
	["Philippe Coutinho"] = 3,
	["Raphaël Varane"] = 3,
	["Raúl González"] = 3,
	["Roberto Firmino"] = 3,
	["Roy Keane"] = 3,
	["Ruud van Nistelrooy"] = 3,
	["Sadio Mané"] = 3,
	["Sergio Busquets"] = 3,
	["Sol Campbell"] = 3,
	["Theo Walcott"] = 3,
	["Vincent Kompany"] = 3,
	["Wesley Sneijder"] = 3,
	["William Saliba"] = 3,
	-- 4
	["Alexis Mac Allister"] = 4,
	["Enzo Fernández"] = 4,
	["Gonzalo Higuaín"] = 4,
	["Ivan Rakitić"] = 4,
	["Javier Mascherano"] = 4,
	["João Cancelo"] = 4,
	["Jürgen Klinsmann"] = 4,
	["Kyle Walker"] = 4,
	["Mats Hummels"] = 4,
	["Michael Ballack"] = 4,
	["Robbie Fowler"] = 4,
	["Robbie Keane"] = 4,
	["Rúben Dias"] = 4,
	["İlkay Gündoğan"] = 4,
	-- 5
	["Emile Heskey"] = 5,
	["Gareth Barry"] = 5,
	["Teddy Sheringham"] = 5,
}

for _, p in players do
	p.fame = p.fame or FAME[p.name] or 3
	p.born = p.born or Generated.bornByName[p.name]
end

-- Join the big generated list (hand-written players are already left out of it).
local handCount = #players
for _, p in Generated.players :: { any } do
	table.insert(players, p :: PlayerRecord)
end

-- Countries each player has played club football in.
for _, p in players do
	local seen: { [string]: boolean } = {}
	local list: { string } = {}
	for _, club in p.clubs do
		local country = ClubCountries[club]
		if country and not seen[country] then
			seen[country] = true
			table.insert(list, country)
		end
	end
	p.countries = list
end

-- This season's numbers.
local byName: { [string]: PlayerRecord } = {}
for _, p in players do
	byName[p.name] = p
end
local unknownSeason: { string } = {}
for name, line in SeasonStats.players :: { [string]: SeasonLine } do
	local p = byName[name]
	if p then
		p.season = table.clone(line)
	else
		table.insert(unknownSeason, name)
	end
end
for name, rating in SeasonRatings.ratings do
	local p = byName[name]
	if p then
		p.season = p.season or {}
		;(p.season :: SeasonLine).rating = rating
	else
		table.insert(unknownSeason, name)
	end
end

return {
	version = DATA_VERSION,
	players = players,
	handCount = handCount,
	source = Generated.source,
	clubCountries = ClubCountries,
	-- Names in SeasonStats.luau / SeasonRatings.luau that match no player
	-- (the tests list them).
	unknownSeasonNames = unknownSeason,
}
