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
		{ name = "County Cup", points = 10, color = Color3.fromRGB(196, 132, 88) },
		{ name = "Regional Shield", points = 15, color = Color3.fromRGB(176, 186, 200) },
		{ name = "Second Tier", points = 25, color = Color3.fromRGB(120, 200, 255) },
		{ name = "Top Flight", points = 35, color = Color3.fromRGB(190, 120, 255) },
		{ name = "Continental Shield", points = 50, color = Color3.fromRGB(255, 150, 60) },
		{ name = "Continental Cup", points = 65, color = Color3.fromRGB(150, 210, 255) },
		{ name = "World Crown", points = 80, color = Color3.fromRGB(255, 205, 70) },
	},

	CABINET_SECONDS = 8, -- trophy cabinet reveal after each question
	STANDINGS_SECONDS = 4, -- leaderboard after each question

	EXAMPLES_SHOWN = 6, -- right answers shown at the reveal that nobody gave

	MAX_ANSWER_LENGTH = 40, -- longest answer the server will read

	-- Autocorrect: a misspelt answer ("aubamayang") shows "Did you mean...?"
	-- and only counts once the player presses Confirm. A surname shared by
	-- several players ("Silva") shows a choice. Suggestions come from the whole
	-- player list, so they never give away whether an answer is right.
	MAX_SUGGESTIONS = 4, -- most names offered at once
	CONFIRM_EXACT = false, -- true: ask to confirm even correctly spelt names

	-- Background music: tracks from Roblox's licensed music library (APM), so
	-- they're cleared for use in Roblox games. Swap in any audio id from the
	-- Creator Store (filter Audio -> Music). Played in a shuffled loop.
	MUSIC = {
		TRACKS = {
			"rbxassetid://1837789259", -- Rock It (APM All-Stars Sports Crew)
			"rbxassetid://1837819488", -- Brick Wall (APM All-Stars Sports Crew)
			"rbxassetid://1846874085", -- Fight Through (APM All-Stars Sports Crew)
			"rbxassetid://1841461968", -- upbeat loop from Roblox's own audio tutorial
		},
		VOLUME = 0.3, -- in the lobby and between clues
		QUIET_VOLUME = 0.12, -- while a clue is open, so it doesn't distract
	},

	-- Name of the folder that holds the RemoteEvents (made by the server).
	REMOTES_FOLDER = "FillionRemotes",

	-- Referee whistle when each question appears. Leave as "" to use the
	-- built-in whistle (made from a Roblox sound, nothing to upload). To use a
	-- real whistle recording: in Studio open Toolbox > Audio, search "whistle",
	-- pick one you're allowed to use (Roblox's own uploads are), right-click >
	-- Copy Asset ID, and paste it here as "rbxassetid://123456".
	-- Referee Whistle, Exterior, Single Blast, from Pro Sound Effects (Roblox's
	-- licensed sound library, free to use in Roblox games).
	WHISTLE_SOUND_ID = "rbxassetid://9118113825",

	-- Fanfare when someone buys something with Robux. Leave as "" for the
	-- built-in one (coin clink, rising run and a sparkle, made from a Roblox
	-- sound). To use your own, paste an audio id here as "rbxassetid://123456".
	PURCHASE_SOUND_ID = "",
}

return table.freeze(Config)
