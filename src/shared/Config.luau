--!strict
--[[
	Game settings. Change a number here, save, and Rojo syncs it into Studio.
	Both the server and the players' screens read this file.
]]

local Config = {
	QUESTIONS_PER_ROUND = 7,

	QUESTION_SECONDS = 30, -- time to answer each question
	REVEAL_SECONDS = 6, -- pause after a question that shows answers nobody gave
	ROUND_END_SECONDS = 10, -- how long the final table stays up
	COUNTDOWN_SECONDS = 5, -- "Round starts in..." before a round

	MIN_PLAYERS_ONLINE = 2, -- an online round needs this many players

	POINTS_PER_ANSWER = 1, -- score for each right answer during a round

	-- Online: once anyone names a player, nobody else can use them in that
	-- question. Set to false to let everyone name the same players.
	SHARED_ANSWERS_ONLINE = true,

	EXAMPLES_SHOWN = 5, -- right answers shown when time runs out

	MAX_ANSWER_LENGTH = 40, -- longest answer the server will read

	-- Name of the folder that holds the RemoteEvents (made by the server).
	REMOTES_FOLDER = "FillionRemotes",
}

return table.freeze(Config)
