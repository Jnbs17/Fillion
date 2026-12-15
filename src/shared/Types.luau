--!strict
--[[
	The shapes of the messages the server sends to players' screens.
	Only types live here: nothing runs.
]]

export type Phase = "lobby" | "waiting" | "countdown" | "question" | "reveal" | "standings" | "roundEnd"
export type Mode = "solo" | "online" | "ranked" | "daily" | "party" | "duel"

-- How a player looks in a match (from progression): level, title, kit colour.
export type Look = {
	level: number,
	title: string?,
	kit: string?, -- hex colour, e.g. "#C8FF2E"
	vip: boolean?,
}

export type TableRow = {
	userId: number,
	name: string,
	score: number, -- points this round
	gained: number, -- points from the last clue (for the leaderboard animation)
	previousRank: number?, -- place before the last clue
	wins: number, -- rounds won this session (online)
	answered: boolean, -- has locked in an answer this question
	isWinner: boolean?,
	look: Look?,
}

-- One player's answer, shown at the reveal.
export type RevealRow = {
	userId: number,
	name: string,
	answer: string?, -- the football player they named (nil = no answer)
	correct: boolean,
	tier: number, -- trophy tier: 0 = no trophy, 1 = most common .. #Config.TIERS = rarest
	points: number,
	fame: number?, -- 1 household name .. 5 deep cut
	sameCount: number, -- how many players gave this answer
	unique: boolean, -- the only one to find it (online)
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
	results: { RevealRow }?, -- reveal: everyone's answers, with trophies
	examples: { string }?, -- reveal: other right answers
	winners: { string }?, -- roundEnd: who topped the table
	best: number?, -- solo: your best round score this session
	newBest: boolean?, -- solo: this round beat your best
	hintUsed: boolean?, -- question: you've used your hint this round
	skipUsed: boolean?, -- question: you've used your skip this round
	rarestUsed: boolean?, -- question: you've used a Golden Answer this round
}

export type Verdict = "locked" | "suggest" | "unknown" | "ambiguous" | "closed" | "already" | "slow"

export type AnswerResult = {
	verdict: Verdict,
	name: string?, -- the player we matched, if any
	text: string, -- message to show
	options: { string }?, -- suggest: names to pick from; send the chosen number back with Confirm
}

-- Client -> server
export type Action = "solo" | "online" | "ranked" | "daily" | "leave"

return {}
