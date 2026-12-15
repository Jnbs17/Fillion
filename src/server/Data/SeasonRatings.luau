--!strict
--[[
	This season's average match ratings, typed in by hand. Rating clues
	("Name a player rated 7.4+ on average this season") are only made when
	`useRatings` is true.

	IMPORTANT: list EVERY player rated `completeFrom` or higher in `label`,
	not just a few. The game marks an answer wrong if the player is missing
	here, so a short list means right answers get rejected. Clues only use
	limits of `completeFrom` and up.

	The draft below is OFF. It was read on 15 Dec 2026 from a ratings table
	at legz.com.au that does not name its ratings provider or its minimum
	games. Check it against Sofascore (or FotMob) and fix any numbers before
	switching it on. Sofascore's and FotMob's ratings are their own data:
	fine for a few typed-in numbers, but ask them before using lots of it.
]]

return {
	label = "Premier League",
	asOf = "15 Dec",
	source = "legz.com.au player ratings table, read 15 Dec 2026 (UNCHECKED)",
	useRatings = false,
	completeFrom = 7.25,
	ratings = {
		["Pascal Groß"] = 7.71,
		["Bruno Fernandes"] = 7.70,
		["João Pedro"] = 7.63,
		["Florian Wirtz"] = 7.56,
		["Dominik Szoboszlai"] = 7.55,
		["Morgan Gibbs-White"] = 7.51,
		["Bukayo Saka"] = 7.51,
		["Martin Ødegaard"] = 7.47,
		["Jan Paul van Hecke"] = 7.47,
		["Rayan Cherki"] = 7.41,
		["Kiernan Dewsbury-Hall"] = 7.41,
		["Declan Rice"] = 7.39,
		["Elliot Anderson"] = 7.39,
		["Johan Manzambi"] = 7.35,
		["Marcos Senesi"] = 7.35,
		["Morgan Rogers"] = 7.35,
		["Diego Gómez"] = 7.33,
		["Konstantinos Tzolakis"] = 7.33,
		["Marcus Tavernier"] = 7.33,
		["Erling Haaland"] = 7.33,
		["Maxim De Cuyper"] = 7.32,
		["Tarik Muharemović"] = 7.31,
		["Caoimhín Kelleher"] = 7.31,
		["Evanilson"] = 7.29,
		["Mohamed Belloumi"] = 7.29,
		["Cole Palmer"] = 7.29,
		["Enzo Fernández"] = 7.26,
		["Granit Xhaka"] = 7.26,
		["Cody Gakpo"] = 7.26,
		["Jack Rudoni"] = 7.25,
	} :: { [string]: number },
}
