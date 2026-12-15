--!strict
--[[
	Shapes of the social messages the server sends to players' screens.
	Only types live here: nothing runs.
]]

export type Person = {
	userId: number,
	name: string,
	friend: boolean, -- a Roblox friend of yours
	busy: string?, -- "In a duel", "Playing ranked"... (nil = free)
	inMyParty: boolean,
}

export type PartyView = {
	id: number,
	leaderId: number,
	members: { Person },
	inGame: boolean, -- the party has a game running
	meInGame: boolean, -- and you're in it
}

-- An open invite or challenge sent to you.
export type Invite = {
	kind: "party" | "duel",
	fromId: number,
	fromName: string,
	expiresAt: number, -- workspace:GetServerTimeNow() when it closes
}

export type View = {
	loaded: boolean,
	tutorialDone: boolean,
	party: PartyView?,
	invites: { Invite },
	people: { Person }, -- everyone else in this server, friends first
	duel: {
		searching: boolean,
		searchers: number, -- people looking for a random opponent right now
		played: number,
		wins: number,
	},
	referrals: {
		joined: number, -- friends who joined from your invites and played a round
		perFriend: string, -- the reward, in words
		welcome: string,
		nextMilestone: { friends: number, name: string }?,
	},
}

-- A pop-up for one player: an invite, a challenge, or a friend in another server.
export type Prompt = {
	kind: "party" | "duel" | "follow",
	fromId: number,
	fromName: string,
	expiresAt: number?,
}

return {}
