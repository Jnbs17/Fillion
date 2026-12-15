--!strict
--[[
	The shapes of the messages the server sends to players' screens.
	Only types live here: nothing runs.
]]

export type Phase = "lobby" | "waiting" | "countdown" | "question" | "reveal" | "roundEnd"
export type Mode = "solo" | "online"

export type TableRow = {
	userId: number,
	name: string,
	score: number, -- right answers this round
	wins: number, -- rounds won this session (online)
	isWinner: boolean?,
}

export type State = {
	phase: Phase,
	mode: Mode?,
	round: number,
	question: number,
	questionsPerRound: number,
	prompt: string?,
	answersPossible: number?, -- how many players in our list fit the question
	endsAt: number?, -- workspace:GetServerTimeNow() when this phase ends
	duration: number?, -- how long this phase lasts in total (for the timer bar)
	needed: number?, -- waiting: players still needed
	rows: { TableRow },
	mine: { string }?, -- your right answers this question
	examples: { string }?, -- reveal: right answers nobody gave
	winners: { string }?, -- roundEnd: who topped the table
	best: number?, -- solo: your best round score this session
}

export type Verdict = "correct" | "repeat" | "taken" | "wrong" | "unknown" | "ambiguous" | "closed" | "slow"

export type AnswerResult = {
	verdict: Verdict,
	name: string?, -- the player we matched, if any
	text: string, -- message to show
	points: number?,
}

export type FeedItem = {
	who: string, -- display name of the Roblox player
	userId: number,
	name: string, -- the football player they named
}

-- Client -> server
export type Action = "solo" | "online" | "leave"

return {}
