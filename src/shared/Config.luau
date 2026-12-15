--!strict
--[[
	Game settings. Change a number here, save, and Rojo syncs it into Studio.
	Both the server and the players' screens read this file.
]]

local Config = {
	QUESTIONS_PER_ROUND = 7,

	QUESTION_SECONDS = 30, -- time to answer; ends early once everyone has answered
	ALL_ANSWERED_PAUSE = 1, -- short beat after the last answer before the reveal
	REVEAL_SECONDS = 7, -- shows everyone's answers
	ROUND_END_SECONDS = 10, -- how long the final table stays up
	COUNTDOWN_SECONDS = 4, -- "Round starts in..." before a round

	MIN_PLAYERS_ONLINE = 2, -- an online round needs this many players

	-- Scoring. Each player gets ONE answer per question.
	POINTS_CORRECT = 100, -- a right answer
	SPEED_BONUS_MAX = 50, -- extra for answering fast (falls to 0 by the end of the timer)
	UNIQUE_BONUS = 50, -- online: extra if nobody else gave the same right answer

	EXAMPLES_SHOWN = 6, -- right answers shown at the reveal that nobody gave

	MAX_ANSWER_LENGTH = 40, -- longest answer the server will read

	-- Name of the folder that holds the RemoteEvents (made by the server).
	REMOTES_FOLDER = "FillionRemotes",
}

return table.freeze(Config)
