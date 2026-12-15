--!strict
--[[
	Social: the tutorial, parties, duels and friend invites.

	Parties
	  A party is a group of friends in this server (up to PARTY.MAX_SIZE).
	  Anyone in a party can invite people; the leader starts a private party
	  game, which keeps going round after round like online play.

	Duels
	  One round, 1v1. Challenge someone in this server, or look for a random
	  opponent (you can play solo while you wait). If one player leaves
	  mid-duel, the other wins.

	Friend invites
	  "Invite friends" opens Roblox's own invite prompt (on the player's
	  screen). Who invited whom comes from Roblox (GetJoinData's
	  ReferredByPlayerId), never from a screen. A brand-new friend gets a
	  welcome gift straight away; the inviter is paid once that friend has
	  played a round with a right answer, wherever the inviter is
	  (Referrals.luau). Each friend counts once, with daily and lifetime caps.

	Screens talk to this through the "FillionSocial" remotes:
	  View   (server -> screen)  party, invites, people here, duel record
	  Prompt (server -> screen)  pop-ups: party invite, duel challenge, friend elsewhere
	  Call   (screen -> server)  button presses; every one is checked here
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local STypes = require(Shared.Social.Types)
local SocialSettings = require(Shared.Social.Settings)
local Rules = require(Shared.Social.Rules)
local Catalog = require(Shared.Progression.Catalog)
local Calendar = require(Shared.Progression.Calendar)
local SeasonPass = require(Shared.Progression.SeasonPass)

local Net = require(script.Parent.Parent.Net)
local Match = require(script.Parent.Parent.Game.Match)
local Profiles = require(script.Parent.Parent.Progression.Profiles)
local Progression = require(script.Parent.Parent.Progression.Service)
local Referrals = require(script.Parent.Referrals)

local Social = {}

-- Remotes -------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "FillionSocial"
local ViewEvent = Instance.new("RemoteEvent")
ViewEvent.Name = "View"
ViewEvent.Parent = folder
local PromptEvent = Instance.new("RemoteEvent")
PromptEvent.Name = "Prompt"
PromptEvent.Parent = folder
local CallFunction = Instance.new("RemoteFunction")
CallFunction.Name = "Call"
CallFunction.Parent = folder
folder.Parent = ReplicatedStorage

-- What Main.server.luau gives us to move players between matches.
export type Deps = {
	matchOf: (Player) -> Match.Match?,
	-- take a player out of their match and show them the lobby
	toLobby: (Player) -> (),
	-- start a new match with these players (each leaves their old one first)
	startMatch: (kind: Types.Mode, players: { Player }, options: Match.Options?) -> Match.Match,
	-- add a player to a running match (leaving their old one first)
	joinMatch: (Player, Match.Match) -> (),
}

local deps: Deps

type Party = {
	id: number,
	leader: Player,
	members: { Player },
	match: Match.Match?,
}

type Invite = {
	kind: "party" | "duel",
	from: Player,
	expiresAt: number,
}

local parties: { [number]: Party } = {}
local partyOf: { [Player]: Party } = {}
local nextPartyId = 0
local invitesTo: { [Player]: { Invite } } = {}
local searching: { Player } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notify(player: Player, title: string, body: string?, kind: string?)
	Progression.notify(player, { kind = (kind or "info") :: any, title = title, body = body })
end

-- Friends ------------------------------------------------------------------------------
-- Roblox friendships between players in this server, looked up once per pair.
local friendCache: { [string]: boolean } = {}

local function pairKey(a: number, b: number): string
	return if a < b then `{a}:{b}` else `{b}:{a}`
end

local function areFriends(a: Player, b: Player): boolean
	return friendCache[pairKey(a.UserId, b.UserId)] == true
end

-- What a player is busy with, in words (nil = free).
local BUSY: { [string]: string } = {
	solo = "Playing solo",
	online = "Playing online",
	ranked = "Playing ranked",
	daily = "Playing the Daily 7",
	party = "In a party game",
	duel = "In a duel",
}
local function busyWith(player: Player): string?
	local m = deps.matchOf(player)
	return if m then BUSY[m.kind] else nil
end

-- Ranked, Daily 7 and duels can't be interrupted (leaving costs rating or the day's try).
local function locked(player: Player): string?
	local m = deps.matchOf(player)
	if m and (m.kind == "ranked" or m.kind == "daily" or m.kind == "duel") then
		return BUSY[m.kind]
	end
	return nil
end

-- Views -------------------------------------------------------------------------------
local function person(viewer: Player, p: Player): STypes.Person
	local party = partyOf[viewer]
	return {
		userId = p.UserId,
		name = p.DisplayName,
		friend = areFriends(viewer, p),
		busy = busyWith(p),
		inMyParty = party ~= nil and partyOf[p] == party,
	}
end

local function liveInvites(player: Player): { Invite }
	local list = invitesTo[player]
	if not list then
		return {}
	end
	local t = now()
	local kept = {}
	for _, inv in list do
		if inv.expiresAt > t and inv.from.Parent then
			table.insert(kept, inv)
		end
	end
	invitesTo[player] = kept
	return kept
end

local function referralView(data: Profiles.Data?): any
	local joined = 0
	if data then
		for _ in data.social.friends do
			joined += 1
		end
	end
	local nextM = Rules.nextMilestone(joined)
	local item = if nextM then Catalog.get(nextM.item) else nil
	local per = SocialSettings.INVITES.PER_FRIEND
	local welcome = SocialSettings.INVITES.WELCOME
	return {
		joined = joined,
		perFriend = `{per.coins} coins + {per.hints} hint{if per.hints == 1 then "" else "s"}`,
		welcome = `{welcome.coins} coins + {welcome.rarest} Golden Answer`,
		nextMilestone = if nextM and item then { friends = nextM.friends, name = item.name } else nil,
	}
end

local function view(player: Player): STypes.View
	local profile = Profiles.get(player)
	local data = if profile then profile.data else nil

	local party = partyOf[player]
	local partyView: STypes.PartyView? = nil
	if party then
		local members = {}
		for _, m in party.members do
			table.insert(members, person(player, m))
		end
		local match = party.match
		partyView = {
			id = party.id,
			leaderId = party.leader.UserId,
			members = members,
			inGame = match ~= nil and match:isAlive(),
			meInGame = match ~= nil and match:isAlive() and match:has(player),
		}
	end

	local invites = {}
	for _, inv in liveInvites(player) do
		table.insert(invites, { kind = inv.kind, fromId = inv.from.UserId, fromName = inv.from.DisplayName, expiresAt = inv.expiresAt })
	end

	local people = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(people, person(player, p))
		end
	end
	table.sort(people, function(a: STypes.Person, b: STypes.Person): boolean
		if a.friend ~= b.friend then
			return a.friend
		end
		return a.name < b.name
	end)

	return {
		loaded = data ~= nil,
		tutorialDone = if data then data.social.tutorialDone else true,
		party = partyView,
		invites = invites,
		people = people,
		duel = {
			searching = table.find(searching, player) ~= nil,
			searchers = #searching,
			played = if data then data.social.duels else 0,
			wins = if data then data.social.duelWins else 0,
		},
		referrals = referralView(data),
	}
end

local function push(player: Player)
	if player.Parent then
		ViewEvent:FireClient(player, view(player))
	end
end

-- Everyone's view changes when someone joins a party or a match: batch it.
local pushPending = false
local function pushAll()
	if pushPending then
		return
	end
	pushPending = true
	task.defer(function()
		pushPending = false
		for _, p in Players:GetPlayers() do
			push(p)
		end
	end)
end
Social.pushAll = pushAll

-- Parties ------------------------------------------------------------------------------
local function stopPartyGame(party: Party)
	local match = party.match
	party.match = nil
	if match and match:isAlive() then
		for _, m in party.members do
			if deps.matchOf(m) == match then
				deps.toLobby(m)
			end
		end
		match:stop()
	end
end

local function leaveParty(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local i = table.find(party.members, player)
	if i then
		table.remove(party.members, i)
	end
	-- out of the party game too
	if party.match and deps.matchOf(player) == party.match and player.Parent then
		deps.toLobby(player)
	end
	if #party.members == 0 then
		stopPartyGame(party)
		parties[party.id] = nil
	else
		if party.leader == player then
			party.leader = party.members[1]
			notify(party.leader, "You're the party leader now")
		end
		for _, m in party.members do
			notify(m, `{player.DisplayName} left the party`)
		end
	end
	pushAll()
end

local function newParty(leader: Player): Party
	nextPartyId += 1
	local party: Party = { id = nextPartyId, leader = leader, members = { leader }, match = nil }
	parties[party.id] = party
	partyOf[leader] = party
	return party
end

local function joinParty(player: Player, party: Party): (boolean, string?)
	if partyOf[player] == party then
		return false, "You're already in this party"
	end
	if #party.members >= SocialSettings.PARTY.MAX_SIZE then
		return false, "That party is full"
	end
	leaveParty(player)
	table.insert(party.members, player)
	partyOf[player] = party
	for _, m in party.members do
		if m ~= player then
			notify(m, `{player.DisplayName} joined the party!`, nil, "reward")
		end
	end
	-- a game is already running: hop straight in if free
	local match = party.match
	if match and match:isAlive() and not locked(player) then
		deps.joinMatch(player, match)
	end
	pushAll()
	return true, nil
end

local function startPartyGame(player: Player): (boolean, string?)
	local party = partyOf[player]
	if not party then
		return false, "Make a party first"
	end
	if party.leader ~= player then
		return false, "Only the party leader can start"
	end
	if #party.members < 2 then
		return false, "Invite someone first: party games need 2 players"
	end
	local match = party.match
	if match and match:isAlive() then
		-- already running: bring in anyone not playing it
		for _, m in party.members do
			if deps.matchOf(m) ~= match and not locked(m) then
				deps.joinMatch(m, match)
			end
		end
		pushAll()
		return true, nil
	end
	local ready: { Player } = {}
	for _, m in party.members do
		local busy = locked(m)
		if busy then
			notify(m, "Your party started a game", `Join from the Party screen when you're done ({string.lower(busy)}).`)
		else
			table.insert(ready, m)
		end
	end
	if #ready < 2 then
		return false, "Not enough of your party is free right now"
	end
	party.match = deps.startMatch("party", ready, { minPlayers = 2 })
	pushAll()
	return true, nil
end

-- Duels ---------------------------------------------------------------------------------
local function stopSearching(player: Player)
	local i = table.find(searching, player)
	if i then
		table.remove(searching, i)
		pushAll()
	end
end

local function startDuel(a: Player, b: Player)
	stopSearching(a)
	stopSearching(b)
	for _, p in { a, b } do
		local list = invitesTo[p]
		if list then
			for i = #list, 1, -1 do
				if list[i].kind == "duel" then
					table.remove(list, i)
				end
			end
		end
	end
	deps.startMatch("duel", { a, b }, { minPlayers = 2, oneRound = true, forfeit = true })
	pushAll()
end

-- Pair up random searchers who are free (anyone in ranked or the Daily 7 waits).
local function matchSearchers()
	local free: { Player } = {}
	for _, p in searching do
		if p.Parent and not locked(p) then
			table.insert(free, p)
		end
	end
	while #free >= 2 do
		local a = table.remove(free, 1) :: Player
		local b = table.remove(free, 1) :: Player
		startDuel(a, b)
	end
end

-- Invites and challenges ----------------------------------------------------------------
local function sendInvite(from: Player, to: Player, kind: "party" | "duel"): (boolean, string?)
	if to == from then
		return false, nil
	end
	if kind == "party" then
		local party = partyOf[from]
		if party and partyOf[to] == party then
			return false, `{to.DisplayName} is already in your party`
		end
		if party and #party.members >= SocialSettings.PARTY.MAX_SIZE then
			return false, "Your party is full"
		end
	else
		local busy = locked(from)
		if busy then
			return false, `Finish what you're playing first`
		end
	end
	local list = liveInvites(to)
	for _, inv in list do
		if inv.from == from and inv.kind == kind then
			return false, "Already sent: waiting for an answer"
		end
	end
	if #list >= 10 then
		return false, `{to.DisplayName} has too many invites right now`
	end
	local seconds = if kind == "party" then SocialSettings.PARTY.INVITE_SECONDS else SocialSettings.DUEL.CHALLENGE_SECONDS
	local invite: Invite = { kind = kind, from = from, expiresAt = now() + seconds }
	table.insert(list, invite)
	invitesTo[to] = list
	if kind == "party" and not partyOf[from] then
		newParty(from)
	end
	PromptEvent:FireClient(to, { kind = kind, fromId = from.UserId, fromName = from.DisplayName, expiresAt = invite.expiresAt })
	pushAll()
	return true, if kind == "party" then `Party invite sent to {to.DisplayName}` else `Challenge sent to {to.DisplayName}`
end

local function answerInvite(player: Player, fromId: number, kind: "party" | "duel", accept: boolean): (boolean, string?)
	local list = liveInvites(player)
	local found: Invite? = nil
	for i, inv in list do
		if inv.from.UserId == fromId and inv.kind == kind then
			found = inv
			table.remove(list, i)
			break
		end
	end
	if not found then
		return false, "That invite has run out"
	end
	local from = found.from
	if not accept then
		notify(from, if kind == "party" then `{player.DisplayName} can't join right now` else `{player.DisplayName} declined the duel`)
		pushAll()
		return true, nil
	end
	if kind == "party" then
		local party = partyOf[from] or newParty(from)
		return joinParty(player, party)
	end
	local mine, theirs = locked(player), locked(from)
	if mine then
		pushAll()
		return false, "Finish what you're playing first"
	elseif theirs then
		pushAll()
		return false, `{from.DisplayName} is busy: {string.lower(theirs)}`
	end
	startDuel(player, from)
	return true, nil
end

-- Rewards -------------------------------------------------------------------------------
-- { coins = 150, rarest = 1 } -> rewards progression can give
local function rewardList(r: { [string]: number }): { SeasonPass.Reward }
	local out: { SeasonPass.Reward } = {}
	for _, kind in { "coins", "hints", "rarest" } do
		local amount = r[kind]
		if amount and amount > 0 then
			local reward: SeasonPass.Reward = { kind = kind :: any, amount = amount }
			table.insert(out, reward)
		end
	end
	return out
end

-- Pay `inviter` for each friend in `friendIds` that the rules allow.
local function payInviter(inviter: Player, friendIds: { number })
	local profile = Profiles.get(inviter)
	if not profile then
		return
	end
	local social = profile.data.social
	local today = Calendar.day(os.time())
	for _, friendId in friendIds do
		local before = 0
		for _ in social.friends do
			before += 1
		end
		local verdict = Rules.inviterPayout(social, inviter.UserId, friendId, today)
		if verdict == "ok" then
			Rules.recordPayout(social, friendId, today)
			local rewards = rewardList(SocialSettings.INVITES.PER_FRIEND)
			for _, itemId in Rules.milestonesBetween(before, before + 1) do
				local reward: SeasonPass.Reward = { kind = "item", id = itemId }
				table.insert(rewards, reward)
				local item = Catalog.get(itemId)
				if item then
					notify(inviter, `Unlocked: {item.name}`, `For inviting {before + 1} friend{if before == 0 then "" else "s"}`, "unlock")
				end
			end
			Progression.give(inviter, rewards)
			local name = "Your friend"
			local friend = Players:GetPlayerByUserId(friendId)
			if friend then
				name = friend.DisplayName
			else
				pcall(function()
					name = Players:GetNameFromUserIdAsync(friendId)
				end)
			end
			notify(inviter, "🤝 Invite reward!", `{name} played their first round. +{SocialSettings.INVITES.PER_FRIEND.coins} coins`, "reward")
		elseif verdict == "daily" then
			-- over today's cap: put it back for tomorrow
			Referrals.queue(inviter.UserId, friendId)
		end
	end
	Profiles.touch(inviter)
	push(inviter)
end

local function collectReferrals(player: Player)
	if not Profiles.get(player) then
		return
	end
	local ids = Referrals.collect(player.UserId)
	if #ids > 0 then
		local ok, err = pcall(payInviter, player, ids)
		if not ok then
			warn("[Fillion] invite rewards failed:", err)
		end
	end
end

-- Joining from an invite -------------------------------------------------------------------
local function launchKind(player: Player): ("party" | "duel")?
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(joinData) ~= "table" then
		return nil
	end
	local raw = joinData.LaunchData
	if typeof(raw) ~= "string" or raw == "" or #raw > 200 then
		return nil
	end
	local decodedOk, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if decodedOk then Rules.launchKind(decoded) else nil
end

local function inviterOf(player: Player): number
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if ok and typeof(joinData) == "table" then
		local id = (joinData :: any).ReferredByPlayerId
		if typeof(id) == "number" and id > 0 and id == math.floor(id) then
			return id
		end
	end
	return 0
end

-- Where to send a player who accepts a "your friend is in another server" pop-up.
local followTargets: { [Player]: { placeId: number, jobId: string, at: number } } = {}

local function onArrived(player: Player, profile: Profiles.Profile)
	local social = profile.data.social
	local inviterId = inviterOf(player)

	-- welcome gift: brand-new players who came from someone's invite
	if Rules.welcomeEligible(profile.data.stats.rounds, social.referredBy, inviterId, player.UserId) then
		social.referredBy = inviterId
		Progression.give(player, rewardList(SocialSettings.INVITES.WELCOME))
		notify(player, "🎁 Welcome gift!", "Thanks for joining your friend. Here's a Golden Answer and some coins.", "reward")
	end

	-- show the right pop-up for what the invite was for
	if inviterId > 0 then
		local inviter = Players:GetPlayerByUserId(inviterId)
		local kind = launchKind(player) or "party"
		if inviter then
			sendInvite(inviter, player, kind)
		else
			local ok, sameServer, _err, placeId, jobId = pcall(function()
				return TeleportService:GetPlayerPlaceInstanceAsync(inviterId)
			end)
			if ok and not sameServer and typeof(placeId) == "number" and placeId == game.PlaceId and typeof(jobId) == "string" and jobId ~= "" then
				local name = "Your friend"
				pcall(function()
					name = Players:GetNameFromUserIdAsync(inviterId)
				end)
				followTargets[player] = { placeId = placeId, jobId = jobId, at = os.clock() }
				PromptEvent:FireClient(player, { kind = "follow", fromId = inviterId, fromName = name })
			end
		end
	end

	collectReferrals(player)
	push(player)
end

local function follow(player: Player): (boolean, string?)
	local target = followTargets[player]
	followTargets[player] = nil
	if not target or os.clock() - target.at > 300 then
		return false, "That's run out: ask your friend to invite you again"
	end
	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(target.placeId, target.jobId, player)
	end)
	if not ok then
		warn("[Fillion] follow teleport failed:", err)
		return false, "Couldn't move you to their server"
	end
	return true, "On your way…"
end

-- Match hooks ------------------------------------------------------------------------------
-- Called after progression's own round-end rewards.
function Social.onRoundEnd(kind: Types.Mode, results: { Match.RoundResult })
	for _, r in results do
		local profile = Profiles.get(r.player)
		if not profile then
			continue
		end
		local social = profile.data.social
		-- duel record
		if kind == "duel" then
			social.duels += 1
			local other = nil
			for _, o in results do
				if o.player ~= r.player then
					other = o
				end
			end
			local draw = other ~= nil and other.score == r.score
			if r.won and not draw then
				social.duelWins += 1
			end
			local otherName = if other then other.player.DisplayName else "your opponent"
			if draw then
				notify(r.player, "⚔️ Duel drawn", `Level with {otherName}. Rematch?`)
			elseif r.won then
				notify(r.player, "⚔️ You won the duel!", `Beat {otherName} {r.score}–{if other then other.score else 0}`, "reward")
			else
				notify(r.player, "⚔️ Duel lost", `{otherName} won {if other then other.score else 0}–{r.score}. Rematch?`)
			end
		end
		-- first round with a right answer: tell whoever invited them
		if r.correct > 0 and social.referredBy > 0 and not social.referralCounted then
			social.referralCounted = true
			local inviterId = social.referredBy
			local friendId = r.player.UserId
			local inviter = Players:GetPlayerByUserId(inviterId)
			task.spawn(function()
				if inviter then
					payInviter(inviter, { friendId })
				else
					Referrals.queue(inviterId, friendId)
				end
			end)
		end
		Profiles.touch(r.player)
	end
	pushAll()
end

-- A duel opponent left mid-round: the one left wins.
function Social.onForfeit(kind: Types.Mode, winner: Player, quitter: Player)
	if kind ~= "duel" then
		return
	end
	local profile = Profiles.get(winner)
	if profile then
		profile.data.social.duels += 1
		profile.data.social.duelWins += 1
		Profiles.touch(winner)
	end
	local loser = Profiles.get(quitter)
	if loser then
		loser.data.social.duels += 1
		Profiles.touch(quitter)
	end
	notify(winner, "⚔️ You win the duel!", `{quitter.DisplayName} left the duel.`, "reward")
	pushAll()
end

-- Extra XP for a party or duel round played with a Roblox friend.
function Social.xpBonus(player: Player, kind: Types.Mode): number
	if kind ~= "party" and kind ~= "duel" then
		return 0
	end
	local match = deps.matchOf(player)
	if not match then
		return 0
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and deps.matchOf(other) == match and areFriends(player, other) then
			return SocialSettings.PARTY.FRIEND_XP_BONUS
		end
	end
	return 0
end

-- Screen calls -----------------------------------------------------------------------------
type Reply = { ok: boolean, message: string? }

local function playerById(id: unknown): Player?
	if typeof(id) ~= "number" or id ~= math.floor(id) or id <= 0 or id > 2 ^ 53 then
		return nil
	end
	return Players:GetPlayerByUserId(id)
end

local function reply(ok: boolean, message: string?): Reply
	return { ok = ok, message = message }
end

local function handleCall(player: Player, action: unknown, a: unknown, b: unknown): Reply
	if typeof(action) ~= "string" then
		return reply(false)
	end
	if not Net.allow(player, "social", 6, 2) then
		return reply(false, "Slow down a little!")
	end
	Progression.active(player)

	if action == "view" then
		push(player)
		return reply(true)
	elseif action == "tutorialDone" then
		local profile = Profiles.get(player)
		if not profile then
			return reply(false)
		end
		if profile.data.social.tutorialDone then
			return reply(true)
		end
		profile.data.social.tutorialDone = true
		Progression.give(player, rewardList({ coins = SocialSettings.TUTORIAL_COINS }))
		push(player)
		return reply(true, `+{SocialSettings.TUTORIAL_COINS} coins for learning the ropes!`)
	elseif action == "partyInvite" or action == "duelChallenge" then
		local target = playerById(a)
		if not target then
			return reply(false, "They've left the server")
		end
		return reply(sendInvite(player, target, if action == "partyInvite" then "party" else "duel"))
	elseif action == "answer" then
		-- a = who it's from, b = { kind, accept }
		if typeof(a) ~= "number" or typeof(b) ~= "table" then
			return reply(false)
		end
		local kind = (b :: any).kind
		local accept = (b :: any).accept
		if (kind ~= "party" and kind ~= "duel") or typeof(accept) ~= "boolean" then
			return reply(false)
		end
		return reply(answerInvite(player, a, kind, accept))
	elseif action == "partyCreate" then
		if not partyOf[player] then
			newParty(player)
			pushAll()
		end
		return reply(true)
	elseif action == "partyLeave" then
		leaveParty(player)
		return reply(true, "You left the party")
	elseif action == "partyKick" then
		local target = playerById(a)
		local party = partyOf[player]
		if not target or not party or party.leader ~= player or partyOf[target] ~= party or target == player then
			return reply(false)
		end
		leaveParty(target)
		notify(target, "You were removed from the party")
		return reply(true, `Removed {target.DisplayName}`)
	elseif action == "partyStart" then
		return reply(startPartyGame(player))
	elseif action == "partyJoinGame" then
		local party = partyOf[player]
		local match = party and party.match
		if not match or not match:isAlive() then
			return reply(false, "Your party isn't playing right now")
		end
		if locked(player) then
			return reply(false, "Finish what you're playing first")
		end
		deps.joinMatch(player, match)
		pushAll()
		return reply(true)
	elseif action == "duelSearch" then
		if locked(player) then
			return reply(false, "Finish what you're playing first")
		end
		if not table.find(searching, player) then
			table.insert(searching, player)
		end
		matchSearchers()
		pushAll()
		return reply(true)
	elseif action == "duelCancel" then
		stopSearching(player)
		return reply(true)
	elseif action == "follow" then
		return reply(follow(player))
	end
	return reply(false)
end

-- Start-up ---------------------------------------------------------------------------------
local function lookUpFriends(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local key = pairKey(player.UserId, other.UserId)
			if friendCache[key] == nil then
				local ok, result = pcall(function()
					return player:IsFriendsWithAsync(other.UserId)
				end)
				if ok then
					friendCache[key] = result == true
				end
			end
		end
	end
	pushAll()
end

function Social.start(d: Deps)
	deps = d
	Progression.setXpBonus(Social.xpBonus)

	Profiles.onLoaded(onArrived)

	Players.PlayerAdded:Connect(function(player)
		task.spawn(lookUpFriends, player)
		pushAll()
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(lookUpFriends, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		stopSearching(player)
		leaveParty(player)
		invitesTo[player] = nil
		followTargets[player] = nil
		for key in friendCache do
			local a, b = string.match(key, "^(%d+):(%d+)$")
			if a == tostring(player.UserId) or b == tostring(player.UserId) then
				friendCache[key] = nil
			end
		end
		pushAll()
	end)

	-- collect invite rewards from other servers now and then, and pair up
	-- duel searchers who've finished what they were playing
	task.spawn(function()
		local elapsed = 0
		while true do
			task.wait(5)
			elapsed += 5
			matchSearchers()
			if elapsed % 120 == 0 then
				for _, player in Players:GetPlayers() do
					task.spawn(collectReferrals, player)
				end
			end
		end
	end)

	CallFunction.OnServerInvoke = function(player: Player, action: unknown, a: unknown, b: unknown): Reply
		local ok, result = pcall(handleCall, player, action, a, b)
		if not ok then
			warn("[Fillion] social call failed:", result)
			return { ok = false, message = "Something went wrong" }
		end
		return result
	end
end

return Social
