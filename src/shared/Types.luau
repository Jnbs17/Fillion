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
	score: number, -- points this round
	wins: number, -- rounds won this session (online)
	answered: boolean, -- has locked in an answer this question
	isWinner: boolean?,
}

-- One player's answer, shown at the reveal.
export type RevealRow = {
	userId: number,
	name: string,
	answer: string?, -- the football player they named (nil = no answer)
	correct: boolean,
	points: number,
	speed: number, -- speed bonus part of points
	unique: boolean, -- got the unique bonus
}

export type State = {
	phase: Phase,
	mode: Mode?,
	round: number,
	question: number,
	questionsPerRound: number,
	category: string?, -- "CLUBS", "NATIONS", "STATS", ...
	prompt: string?,
	answersPossible: number?, -- how many players in our list fit the question
	endsAt: number?, -- workspace:GetServerTimeNow() when this phase ends
	duration: number?, -- how long this phase lasts in total (for the timer bar)
	needed: number?, -- waiting: players still needed
	rows: { TableRow },
	myAnswer: string?, -- question: the answer you locked in
	results: { RevealRow }?, -- reveal: everyone's answers
	examples: { string }?, -- reveal: other right answers
	winners: { string }?, -- roundEnd: who topped the table
	best: number?, -- solo: your best round score this session
	newBest: boolean?, -- solo: this round beat your best
}

export type Verdict = "locked" | "unknown" | "ambiguous" | "closed" | "already" | "slow"

export type AnswerResult = {
	verdict: Verdict,
	name: string?, -- the player we matched, if any
	text: string, -- message to show
}

-- Client -> server
export type Action = "solo" | "online" | "leave"

return {}
