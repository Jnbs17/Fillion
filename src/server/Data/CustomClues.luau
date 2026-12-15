--!strict
--[[
	Hand-made clues: a question and its full list of right answers.

	This is the easiest place to add your own questions. Copy a block,
	change the words, list EVERY right answer (an answer missing from the
	list is marked wrong), and add where you checked it.

	  prompt    What the player sees.
	  category  Short label above the clue: HONOURS, STATS, CLUBS, ...
	  answers   Full names, spelled exactly as in the player lists
	            (Players.luau or WikidataPlayers.luau). The tests tell you if
	            a name matches nobody; add that player to Players.luau first.
	  source    Where the list was checked, and when.

	A clue needs at least 4 answers that are in the player lists.
]]

export type Clue = {
	prompt: string,
	category: string?,
	answers: { string },
	source: string,
}

local clues: { Clue } = {
	{
		prompt = "Name a Premier League Golden Boot winner",
		category = "HONOURS",
		answers = {
			"Teddy Sheringham", "Andy Cole", "Alan Shearer", "Chris Sutton", "Dion Dublin", "Michael Owen",
			"Dwight Yorke", "Jimmy Floyd Hasselbaink", "Kevin Phillips", "Thierry Henry", "Ruud van Nistelrooy",
			"Didier Drogba", "Cristiano Ronaldo", "Nicolas Anelka", "Carlos Tevez", "Dimitar Berbatov",
			"Robin van Persie", "Luis Suárez", "Sergio Agüero", "Harry Kane", "Jamie Vardy",
			"Pierre-Emerick Aubameyang", "Mohamed Salah", "Sadio Mané", "Son Heung-min", "Erling Haaland",
		},
		source = "English Wikipedia, Premier League Golden Boot (1992-93 to 2025-26), checked 15 Dec 2026",
	},
	{
		prompt = "Name a player who won the PFA Players' Player of the Year in the Premier League era",
		category = "HONOURS",
		answers = {
			"Paul McGrath", "Eric Cantona", "Alan Shearer", "Les Ferdinand", "Dennis Bergkamp", "David Ginola",
			"Roy Keane", "Teddy Sheringham", "Ruud van Nistelrooy", "Thierry Henry", "John Terry",
			"Steven Gerrard", "Cristiano Ronaldo", "Ryan Giggs", "Wayne Rooney", "Gareth Bale",
			"Robin van Persie", "Luis Suárez", "Eden Hazard", "Riyad Mahrez", "N'Golo Kanté", "Mohamed Salah",
			"Virgil van Dijk", "Kevin De Bruyne", "Erling Haaland", "Phil Foden", "Bruno Fernandes",
		},
		source = "English Wikipedia, PFA Players' Player of the Year (1992-93 to 2025-26), checked 15 Dec 2026",
	},
	{
		prompt = "Name a player who was top scorer at a World Cup (1966 or later)",
		category = "HONOURS",
		answers = {
			"Eusébio", "Gerd Müller", "Grzegorz Lato", "Mario Kempes", "Paolo Rossi", "Gary Lineker",
			"Salvatore Schillaci", "Oleg Salenko", "Hristo Stoichkov", "Davor Šuker", "Ronaldo Nazário",
			"Miroslav Klose", "Thomas Müller", "James Rodríguez", "Harry Kane", "Kylian Mbappé",
		},
		source = "English Wikipedia, FIFA World Cup awards (Golden Boot, 1966-2026), checked 15 Dec 2026",
	},
	{
		prompt = "Name a winner of the European Golden Shoe (1997-98 or later)",
		category = "HONOURS",
		answers = {
			"Nikos Machlas", "Mário Jardel", "Kevin Phillips", "Henrik Larsson", "Roy Makaay", "Thierry Henry",
			"Diego Forlán", "Luca Toni", "Francesco Totti", "Cristiano Ronaldo", "Lionel Messi", "Luis Suárez",
			"Ciro Immobile", "Robert Lewandowski", "Erling Haaland", "Harry Kane", "Kylian Mbappé",
		},
		source = "English Wikipedia, European Golden Shoe (1997-98 to 2025-26), checked 15 Dec 2026",
	},
}

return {
	clues = clues,
}
