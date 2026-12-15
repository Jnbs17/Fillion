--!strict
--[[
	Game settings. Change a number here, save, and Rojo syncs it into Studio.
	Both the server and the players' screens read this file.
]]

local Config = {
	QUESTIONS_PER_ROUND = 7,

	QUESTION_SECONDS = 30, -- time to answer; ends early once everyone has answered
	ALL_ANSWERED_PAUSE = 1, -- short beat after the last answer before the reveal
	ROUND_END_SECONDS = 10, -- how long the final table stays up
	COUNTDOWN_SECONDS = 4, -- "Round starts in..." before a round

	MIN_PLAYERS_ONLINE = 2, -- an online round needs this many players

	-- Scoring. Each player gets ONE answer per question. A right answer wins a
	-- trophy: the more niche the answer, the bigger the trophy and the points.
	-- Tiers go from most common (first) to rarest (last). Change names, points
	-- or colours here; the trophy cabinet reads them.
	TIERS = {
		{ name = "League Two", points = 10, color = Color3.fromRGB(196, 132, 88) },
		{ name = "League One", points = 15, color = Color3.fromRGB(176, 186, 200) },
		{ name = "Championship", points = 25, color = Color3.fromRGB(120, 200, 255) },
		{ name = "Premier League", points = 35, color = Color3.fromRGB(190, 120, 255) },
		{ name = "Europa League", points = 50, color = Color3.fromRGB(255, 150, 60) },
		{ name = "Champions League", points = 65, color = Color3.fromRGB(150, 210, 255) },
		{ name = "World Cup", points = 80, color = Color3.fromRGB(255, 205, 70) },
	},

	CABINET_SECONDS = 8, -- trophy cabinet reveal after each question
	STANDINGS_SECONDS = 4, -- leaderboard after each question

	EXAMPLES_SHOWN = 6, -- right answers shown at the reveal that nobody gave

	MAX_ANSWER_LENGTH = 40, -- longest answer the server will read

	-- Name of the folder that holds the RemoteEvents (made by the server).
	REMOTES_FOLDER = "FillionRemotes",

	-- Referee whistle when each question appears. Leave as "" to use the
	-- built-in whistle (made from a Roblox sound, nothing to upload). To use a
	-- real whistle recording: in Studio open Toolbox > Audio, search "whistle",
	-- pick one you're allowed to use (Roblox's own uploads are), right-click >
	-- Copy Asset ID, and paste it here as "rbxassetid://123456".
	WHISTLE_SOUND_ID = "",
}

return table.freeze(Config)
