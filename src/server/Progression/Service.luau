--!strict
--[[
	Progression: XP and levels, coins, the Daily 7 and streaks, daily
	challenges, weekly events, ranked ratings, the season pass, cosmetics,
	helpers, leaderboards and the shop.

	Main.server.luau starts it and plugs its hooks into every match. Players'
	screens talk to it through the "FillionProgress" remotes:

	  Snapshot (server -> screen)  everything the hub shows about you
	  Notice   (server -> screen)  toasts: level up, rewards, streaks...
	  Call     (screen -> server)  hub buttons: buy, equip, claim, boards...

	Nothing a screen sends is trusted: every Call is type-checked,
	rate-limited and checked against your saved progress here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PTypes = require(Shared.Progression.Types)
local Settings = require(Shared.Progression.Settings)
local Catalog = require(Shared.Progression.Catalog)
local Levels = require(Shared.Progression.Levels)
local Calendar = require(Shared.Progression.Calendar)
local Ranked = require(Shared.Progression.Ranked)
local Challenges = require(Shared.Progression.Challenges)
local SeasonPass = require(Shared.Progression.SeasonPass)
local Playtime = require(Shared.Progression.Playtime)

local Net = require(script.Parent.Parent.Net)
local Match = require(script.Parent.Parent.Game.Match)
local Profiles = require(script.Parent.Profiles)
local Passes = require(script.Parent.Passes)
local Leaderboards = require(script.Parent.Leaderboards)
local Shop = require(script.Parent.Shop)
local StadiumBridge = require(script.Parent.StadiumBridge)

type Data = Profiles.Data

local Service = {}

-- Remotes ------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "FillionProgress"
local SnapshotEvent = Instance.new("RemoteEvent")
SnapshotEvent.Name = "Snapshot"
SnapshotEvent.Parent = folder
local NoticeEvent = Instance.new("RemoteEvent")
NoticeEvent.Name = "Notice"
NoticeEvent.Parent = folder
local CallFunction = Instance.new("RemoteFunction")
CallFunction.Name = "Call"
CallFunction.Parent = folder
folder.Parent = ReplicatedStorage

-- Private (and reserved) servers: no ranked, so nobody can farm rating with friends.
local isPrivateServer = game.PrivateServerId ~= ""

local matchOf: (Player) -> Match.Match? = function()
	return nil
end

function Service.notify(player: Player, notice: PTypes.Notice)
	NoticeEvent:FireClient(player, notice)
end
local notify = Service.notify

-- Keeping saves current ------------------------------------------------------------
-- New day / week / season: reset the parts that run on a clock.
local function refresh(data: Data, now: number)
	local today = Calendar.day(now)
	if data.playtime.day ~= today then
		data.playtime = { day = today, seconds = 0, reached = 0 }
	end
	if data.daily.challengeDay ~= today then
		data.daily.challengeDay = today
		data.daily.progress = {}
		data.daily.claimed = {}
	end
	local week = Calendar.week(now)
	if data.weekly.week ~= week then
		data.weekly = { week = week, points = 0 }
	end
	local event = Calendar.event(now)
	if data.event.week ~= week or data.event.id ~= event.id then
		data.event = { id = event.id, week = week, rounds = 0 }
	end
	local season = Calendar.season(now)
	if data.season.number ~= season then
		data.season = { number = season, xp = 0, premium = false, claimedFree = {}, claimedPremium = {} }
	end
	local rankedSeason = Calendar.rankedSeason(now)
	if data.ranked.season ~= rankedSeason then
		if data.ranked.season ~= 0 then
			-- soft reset: everyone moves halfway back to the start
			data.ranked.rating = math.floor((data.ranked.rating + Settings.RANKED.START_RATING) / 2)
		end
		data.ranked.season = rankedSeason
		data.ranked.games = 0
		data.ranked.wins = 0
	end
end

-- A reward in words: "100 coins", "Snowfall".
local function rewardWords(r: SeasonPass.Reward): string
	if r.kind == "coins" then
		return `{r.amount} coins`
	elseif r.kind == "hints" then
		return `{r.amount} hint{if r.amount == 1 then "" else "s"}`
	elseif r.kind == "skips" then
		return `{r.amount} skip{if r.amount == 1 then "" else "s"}`
	elseif r.kind == "rarest" then
		return `{r.amount} Golden Answer{if r.amount == 1 then "" else "s"}`
	end
	local item = Catalog.get(r.id or "")
	return if item then item.name else "a reward"
end

local function currentStreak(data: Data, today: number): number
	return if data.daily.lastDay >= today - 1 then data.daily.streak else 0
end

-- Snapshot -------------------------------------------------------------------------
local function snapshot(player: Player, profile: Profiles.Profile): PTypes.Snapshot
	local data = profile.data
	local now = os.time()
	refresh(data, now)
	local today = Calendar.day(now)
	local level, into, needed = Levels.fromXp(data.xp)
	local division = Ranked.division(data.ranked.rating)
	local event = Calendar.event(now)
	local eventReward = Catalog.eventReward(event.id)

	local challenges: { PTypes.ChallengeView } = {}
	for _, c in Challenges.forDay(today) do
		table.insert(challenges, {
			id = c.id,
			text = c.text,
			progress = data.daily.progress[c.id] or 0,
			goal = c.goal,
			done = data.daily.claimed[c.id] == true,
			coins = c.coins,
			xp = c.xp,
		})
	end

	local inventory = {}
	for id in data.inventory do
		table.insert(inventory, id)
	end

	return {
		loaded = true,
		offline = Profiles.isOffline(),
		level = level,
		xp = data.xp,
		xpInto = into,
		xpNeeded = needed,
		coins = data.coins,
		tokens = { hint = data.tokens.hint, skip = data.tokens.skip, rarest = data.tokens.rarest },
		playtime = (function()
			local nextMilestone = Playtime.MILESTONES[data.playtime.reached + 1]
			return {
				seconds = data.playtime.seconds,
				reached = data.playtime.reached,
				total = #Playtime.MILESTONES,
				nextMinutes = if nextMilestone then nextMilestone.minutes else nil,
				nextReward = if nextMilestone then rewardWords(nextMilestone.reward) else nil,
			}
		end)(),
		streak = currentStreak(data, today),
		bestStreak = data.daily.best,
		dailyDone = data.daily.lastDay == today or data.daily.startedDay == today,
		dailyScore = if data.daily.lastDay == today then data.daily.score else nil,
		challenges = challenges,
		ranked = {
			rating = data.ranked.rating,
			division = division.name,
			divisionColor = division.color,
			games = data.ranked.games,
			wins = data.ranked.wins,
			unlocked = level >= Settings.RANKED.MIN_LEVEL,
			minLevel = Settings.RANKED.MIN_LEVEL,
			available = not isPrivateServer,
		},
		weeklyPoints = data.weekly.points,
		event = {
			id = event.id,
			name = event.name,
			blurb = event.blurb,
			emoji = event.emoji,
			color = event.color,
			rounds = data.event.rounds,
			goal = event.goal,
			done = data.event.rounds >= event.goal,
			rewardName = if eventReward then eventReward.name else "",
			xp = event.xp,
		},
		season = {
			number = data.season.number,
			tier = SeasonPass.tier(data.season.xp),
			seasonXp = data.season.xp,
			xpPerTier = Settings.SEASON.XP_PER_TIER,
			tiers = Settings.SEASON.TIERS,
			premium = data.season.premium,
			claimedFree = data.season.claimedFree,
			claimedPremium = data.season.claimedPremium,
			endsIn = Calendar.secondsToNextSeason(now),
		},
		inventory = inventory,
		equipped = data.equipped,
		passes = Passes.all(player),
		stats = { rounds = data.stats.rounds, wins = data.stats.wins, correct = data.stats.correct, worldCups = data.stats.worldCups },
	}
end

local function setLevelStat(player: Player, level: number)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local existing = stats:FindFirstChild("Level")
	local value: IntValue
	if existing and existing:IsA("IntValue") then
		value = existing
	else
		value = Instance.new("IntValue")
		value.Name = "Level"
		value.Parent = stats
	end
	value.Value = level
end

local function push(player: Player)
	local profile = Profiles.get(player)
	if profile then
		local snap = snapshot(player, profile)
		SnapshotEvent:FireClient(player, snap)
		setLevelStat(player, snap.level)
	end
end
Service.push = push

-- Granting things ---------------------------------------------------------------------
local function grantItem(player: Player, data: Data, id: string, quiet: boolean?): boolean
	local item = Catalog.get(id)
	if not item or data.inventory[id] then
		return false
	end
	data.inventory[id] = true
	if not quiet then
		notify(player, { kind = "unlock", title = `Unlocked: {item.name}`, body = `New {item.kind} in your locker` })
	end
	return true
end

local function addCoins(player: Player, data: Data, amount: number, doubled: boolean)
	if amount <= 0 then
		return
	end
	local total = if doubled and Passes.has(player, "doubleCoins") then amount * 2 else amount
	data.coins += math.floor(total)
end

local function addXp(player: Player, data: Data, amount: number)
	if amount <= 0 then
		return
	end
	local before = Levels.fromXp(data.xp)
	data.xp += math.floor(amount)
	data.season.xp += math.floor(amount)
	local after = Levels.fromXp(data.xp)
	for level = before + 1, after do
		local unlocks = Catalog.unlockedAt(level)
		local names = {}
		for _, item in unlocks do
			if grantItem(player, data, item.id, true) then
				table.insert(names, item.name)
			end
		end
		local body = if #names > 0 then "Unlocked: " .. table.concat(names, ", ") else nil
		if level == Settings.RANKED.MIN_LEVEL then
			body = (if body then body .. ". " else "") .. "Ranked is now open!"
		end
		notify(player, { kind = "levelUp", title = `Level {level}!`, body = body })
	end
end

-- Anything earned by level that a save is missing (e.g. items added later).
local function catchUpUnlocks(player: Player, data: Data)
	local level = Levels.fromXp(data.xp)
	for _, item in Catalog.items do
		if item.level and item.level <= level then
			grantItem(player, data, item.id, true)
		end
	end
	if Passes.has(player, "vip") then
		grantItem(player, data, "title_vip", true)
	end
end

local function grantReward(player: Player, data: Data, reward: SeasonPass.Reward)
	if reward.kind == "coins" then
		data.coins += reward.amount or 0
	elseif reward.kind == "hints" then
		data.tokens.hint += reward.amount or 0
	elseif reward.kind == "skips" then
		data.tokens.skip += reward.amount or 0
	elseif reward.kind == "rarest" then
		data.tokens.rarest += reward.amount or 0
	elseif reward.kind == "item" and reward.id then
		grantItem(player, data, reward.id, true)
	end
end

local function challengeProgress(player: Player, data: Data, stat: string, amount: number)
	if amount <= 0 then
		return
	end
	for _, c in Challenges.forDay(data.daily.challengeDay) do
		if c.stat == stat and not data.daily.claimed[c.id] then
			local progress = math.min(c.goal, (data.daily.progress[c.id] or 0) + amount)
			data.daily.progress[c.id] = progress
			if progress >= c.goal then
				data.daily.claimed[c.id] = true
				data.coins += c.coins
				addXp(player, data, c.xp)
				notify(player, { kind = "reward", title = "Challenge complete!", body = `{c.text}  ·  +{c.coins} coins  ·  +{c.xp} XP` })
			end
		end
	end
end

-- Playtime rewards ------------------------------------------------------------------
local lastActive: { [Player]: number } = {}

-- Call when a player does something (answers, presses a button).
function Service.active(player: Player)
	lastActive[player] = os.clock()
end

local PLAYTIME_TICK = 10

local function tickPlaytime(player: Player)
	local profile = Profiles.get(player)
	local seen = lastActive[player]
	if not profile or not seen or os.clock() - seen > Settings.PLAYTIME_ACTIVE_WINDOW then
		return
	end
	local data = profile.data
	refresh(data, os.time())
	local pt = data.playtime
	pt.seconds += PLAYTIME_TICK
	local reached = Playtime.reached(pt.seconds)
	local changed = false
	while pt.reached < reached do
		pt.reached += 1
		local m = Playtime.MILESTONES[pt.reached]
		local reward = m.reward
		local words = rewardWords(reward)
		if reward.kind == "item" and reward.id and data.inventory[reward.id] then
			data.coins += Playtime.ALREADY_OWNED_COINS
			words = `{Playtime.ALREADY_OWNED_COINS} coins (you own {words})`
		else
			grantReward(player, data, reward)
		end
		notify(player, { kind = "reward", title = `🎁 {m.minutes} minutes played!`, body = `Playtime reward: {words}` })
		changed = true
	end
	Profiles.touch(player)
	-- the lobby countdown updates every minute, and on every reward
	if changed or pt.seconds % 60 == 0 then
		push(player)
	end
end

-- Daily 7 -------------------------------------------------------------------------
local function finishDaily(player: Player, data: Data, score: number, today: number)
	local d = data.daily
	if d.lastDay == today then
		return
	end
	d.streak = if d.lastDay == today - 1 then d.streak + 1 else 1
	d.best = math.max(d.best, d.streak)
	d.lastDay = today
	d.score = score
	local streakCoins = Settings.STREAK_COINS[math.min(d.streak, #Settings.STREAK_COINS)]
	addCoins(player, data, streakCoins, true)
	local extra = ""
	if d.streak % Settings.STREAK_HINT_EVERY == 0 then
		data.tokens.hint += 1
		extra = "  ·  +1 hint"
	end
	Leaderboards.submit(player, "daily", score)
	notify(player, {
		kind = "streak",
		title = `🔥 {d.streak}-day streak!`,
		body = `+{streakCoins} coins{extra}. Come back tomorrow to keep it going.`,
	})
end

-- Ranked -----------------------------------------------------------------------------
local function applyRanked(results: { Match.RoundResult })
	local ratings: { number }, scores: { number } = {}, {}
	local datas: { [number]: Data } = {}
	for i, r in results do
		local profile = Profiles.get(r.player)
		ratings[i] = if profile then profile.data.ranked.rating else Settings.RANKED.START_RATING
		scores[i] = r.score
		if profile then
			datas[i] = profile.data
		end
	end
	local changes = Ranked.changes(ratings, scores)
	for i, r in results do
		local data = datas[i]
		if data then
			local before = Ranked.division(data.ranked.rating)
			data.ranked.rating = math.max(0, data.ranked.rating + changes[i])
			data.ranked.peak = math.max(data.ranked.peak, data.ranked.rating)
			data.ranked.games += 1
			if r.won then
				data.ranked.wins += 1
			end
			local after = Ranked.division(data.ranked.rating)
			Leaderboards.submit(r.player, "ranked", data.ranked.rating)
			local sign = if changes[i] >= 0 then "+" else ""
			notify(r.player, {
				kind = "rating",
				title = if after.min ~= before.min then (if after.min > before.min then `Promoted to {after.name}!` else `Relegated to {after.name}`) else `{sign}{changes[i]} rating`,
				body = `{after.name}  ·  {data.ranked.rating} rating`,
				color = after.color,
			})
		end
	end
end

-- Match hooks ---------------------------------------------------------------------------
-- Extra XP from other systems (Social: playing with a friend). 0.1 = +10%.
local xpBonus: (Player, Types.Mode) -> number = function()
	return 0
end
function Service.setXpBonus(fn: (Player, Types.Mode) -> number)
	xpBonus = fn
end

-- Give rewards from other systems (Social: invites, the tutorial) and save.
function Service.give(player: Player, rewards: { SeasonPass.Reward }): boolean
	local profile = Profiles.get(player)
	if not profile then
		return false
	end
	for _, reward in rewards do
		grantReward(player, profile.data, reward)
	end
	Profiles.touch(player)
	push(player)
	return true
end

local function onRoundStart(kind: Types.Mode, players: { Player })
	if kind ~= "daily" then
		return
	end
	local today = Calendar.day(os.time())
	for _, player in players do
		local profile = Profiles.get(player)
		if profile then
			profile.data.daily.startedDay = today
			Profiles.touch(player)
		end
	end
end

local function onRoundEnd(kind: Types.Mode, results: { Match.RoundResult })
	local now = os.time()
	local today = Calendar.day(now)
	local event = Calendar.event(now)
	if kind == "ranked" then
		applyRanked(results)
	end
	for _, r in results do
		local player = r.player
		local profile = Profiles.get(player)
		if not profile then
			continue
		end
		local data = profile.data
		refresh(data, now)

		-- A round only counts if you got at least one answer right, so
		-- standing AFK in a server earns nothing.
		local played = r.correct > 0
		data.stats.rounds += 1
		data.stats.correct += r.correct
		local xp = if played then Settings.XP.ROUND_PLAYED else 0
		local rare = 0
		for _, tier in r.tiers do
			xp += Settings.XP.PER_CORRECT + Settings.XP.PER_TIER * tier
			if tier >= 4 then
				rare += 1
			end
			if tier >= #Config.TIERS then
				data.stats.worldCups += 1
			end
		end
		local coins = math.floor(r.score / Settings.COINS.PER_POINTS)
		if r.won then
			xp += Settings.XP.ROUND_WIN
			coins += Settings.COINS.ROUND_WIN
			data.stats.wins += 1
		end
		if kind == "daily" then
			xp += Settings.XP.DAILY_7
			coins += Settings.COINS.DAILY_7
			finishDaily(player, data, r.score, today)
		elseif kind == "solo" then
			data.stats.soloBest = math.max(data.stats.soloBest, r.score)
		end
		local multiplier = event.xp * (if Passes.has(player, "vip") then 1 + Settings.XP.VIP_BONUS else 1) * (1 + xpBonus(player, kind))
		xp = math.floor(xp * multiplier)
		addCoins(player, data, coins, true)

		data.weekly.points += r.score
		Leaderboards.submit(player, "weekly", data.weekly.points)

		if played then
			data.event.rounds += 1
		end
		if played and data.event.rounds == event.goal then
			local reward = Catalog.eventReward(event.id)
			if reward then
				grantItem(player, data, reward.id, true)
				notify(player, { kind = "event", title = `{event.emoji} {event.name} complete!`, body = `Limited trophy unlocked: {reward.name}`, color = event.color })
			end
		end

		notify(player, {
			kind = "reward",
			title = `+{xp} XP  ·  +{if Passes.has(player, "doubleCoins") then coins * 2 else coins} coins`,
			body = if event.xp > 1 then `{event.name}: XP x{event.xp}` else nil,
		})
		addXp(player, data, xp)

		if played then
			challengeProgress(player, data, "rounds", 1)
		end
		challengeProgress(player, data, "correct", r.correct)
		challengeProgress(player, data, "rare", rare)
		challengeProgress(player, data, "points", r.score)
		if r.won then
			challengeProgress(player, data, "win", 1)
		end
		if kind == "daily" then
			challengeProgress(player, data, "daily", 1)
		elseif kind == "ranked" then
			challengeProgress(player, data, "ranked", 1)
		end

		Profiles.touch(player)
		push(player)
	end
end

local function onLeave(kind: Types.Mode, player: Player, midRound: boolean)
	if kind ~= "ranked" or not midRound then
		return
	end
	local profile = Profiles.get(player)
	if not profile then
		return
	end
	local ranked = profile.data.ranked
	ranked.rating = math.max(0, ranked.rating - Settings.RANKED.LEAVE_PENALTY)
	ranked.games += 1
	Leaderboards.submit(player, "ranked", ranked.rating)
	Profiles.touch(player)
	if player.Parent then
		notify(player, { kind = "rating", title = `-{Settings.RANKED.LEAVE_PENALTY} rating`, body = "Leaving a ranked round early counts as a loss." })
		push(player)
	end
end

local function boosts(): { [string]: number }?
	return Calendar.event(os.time()).boosts
end

local function look(player: Player): Types.Look?
	local profile = Profiles.get(player)
	if not profile then
		return nil
	end
	local data = profile.data
	local title = Catalog.get(data.equipped.title or "")
	local kit = Catalog.get(data.equipped.kit or "")
	return {
		level = (Levels.fromXp(data.xp)),
		title = if title then title.name else nil,
		kit = if kit then kit.color else nil,
		vip = if Passes.has(player, "vip") then true else nil,
	}
end

Service.hooks = {
	onRoundStart = onRoundStart,
	onRoundEnd = onRoundEnd,
	onLeave = onLeave,
	boosts = boosts,
	look = look,
}

-- Who may join which mode. Returns ok, reason.
function Service.canJoin(player: Player, kind: Types.Mode): (boolean, string?)
	if kind ~= "ranked" and kind ~= "daily" then
		return true, nil
	end
	local profile = Profiles.get(player)
	if not profile then
		return false, "Still loading your progress…"
	end
	local data = profile.data
	if kind == "ranked" then
		if isPrivateServer then
			return false, "Ranked isn't available in private servers"
		end
		local level = Levels.fromXp(data.xp)
		if level < Settings.RANKED.MIN_LEVEL then
			return false, `Ranked opens at level {Settings.RANKED.MIN_LEVEL}`
		end
		return true, nil
	end
	local today = Calendar.day(os.time())
	if data.daily.lastDay == today or data.daily.startedDay == today then
		return false, "You've played today's Daily 7. New clues at midnight (UTC)!"
	end
	return true, nil
end

-- Helpers (hint / skip) ------------------------------------------------------------------
local function useHelper(player: Player, helper: string): (boolean, string)
	local rule = Settings.HELPERS[helper]
	local match = matchOf(player)
	if not rule or not match then
		return false, "Join a round first"
	end
	if not rule.modes[match.kind] then
		local fairName = if match.kind == "ranked" then "Ranked" elseif match.kind == "daily" then "the Daily 7" elseif match.kind == "duel" then "duels" else nil
		return false, if fairName
			then `No {string.lower(rule.name)}s in {fairName}: it's a fair fight!`
			else `{rule.name}s only work in solo`
	end
	local profile = Profiles.get(player)
	if not profile then
		return false, "Still loading your progress…"
	end
	local data = profile.data
	local today = Calendar.day(os.time())
	local free = helper == "hint" and Passes.has(player, "vip") and data.daily.freeHintDay ~= today
	local tokens = data.tokens :: { [string]: number }
	if not free and (tokens[helper] or 0) <= 0 then
		return false, `You're out of {string.lower(rule.name)}s. Get more in the shop.`
	end
	local ok, text = match:useHelper(player, helper)
	if ok then
		if free then
			data.daily.freeHintDay = today
		else
			tokens[helper] -= 1
		end
		Profiles.touch(player)
		push(player)
	end
	return ok, text
end

-- Calls from the hub -----------------------------------------------------------------------
type Reply = { ok: boolean, message: string?, board: PTypes.Board? }

local function buyItem(player: Player, data: Data, id: unknown): Reply
	if typeof(id) ~= "string" then
		return { ok = false }
	end
	local item = Catalog.get(id)
	if not item or not item.coins then
		return { ok = false, message = "That isn't sold for coins" }
	end
	if item.kind == "stadium" and not Settings.STADIUM_EXTRAS_ENABLED then
		return { ok = false, message = "Not on sale yet" }
	end
	if data.inventory[id] then
		return { ok = false, message = "You already own it" }
	end
	if data.coins < item.coins then
		return { ok = false, message = `You need {item.coins - data.coins} more coins` }
	end
	data.coins -= item.coins
	data.inventory[id] = true
	return { ok = true, message = `Bought {item.name}!` }
end

local function buyHelper(data: Data, helper: unknown): Reply
	if typeof(helper) ~= "string" then
		return { ok = false }
	end
	local rule = Settings.HELPERS[helper]
	if not rule then
		return { ok = false }
	end
	if data.coins < rule.coins then
		return { ok = false, message = `You need {rule.coins - data.coins} more coins` }
	end
	data.coins -= rule.coins
	local tokens = data.tokens :: { [string]: number }
	tokens[helper] = (tokens[helper] or 0) + 1
	return { ok = true, message = `+1 {string.lower(rule.name)}` }
end

local function equip(player: Player, data: Data, id: unknown): Reply
	if typeof(id) ~= "string" then
		return { ok = false }
	end
	local item = Catalog.get(id)
	if not item or not data.inventory[id] then
		return { ok = false, message = "You don't own that yet" }
	end
	data.equipped[item.kind] = id
	if item.kind == "stadium" then
		StadiumBridge.applyDecoration(player, id)
	end
	return { ok = true, message = `Equipped {item.name}` }
end

local function claim(player: Player, data: Data, tier: unknown, track: unknown): Reply
	if typeof(tier) ~= "number" or tier ~= math.floor(tier) or tier < 1 or tier > Settings.SEASON.TIERS then
		return { ok = false }
	end
	if track ~= "free" and track ~= "premium" then
		return { ok = false }
	end
	if SeasonPass.tier(data.season.xp) < tier then
		return { ok = false, message = "Reach that tier first" }
	end
	if track == "premium" and not data.season.premium then
		return { ok = false, message = "That reward is on the premium track" }
	end
	local list = if track == "free" then data.season.claimedFree else data.season.claimedPremium
	if table.find(list, tier) then
		return { ok = false, message = "Already claimed" }
	end
	table.insert(list, tier)
	local free, premium = SeasonPass.rewards(tier, data.season.number)
	grantReward(player, data, if track == "free" then free else premium)
	return { ok = true, message = `Tier {tier} reward claimed!` }
end

local BOARDS = { weekly = true, daily = true, ranked = true }

local function board(player: Player, data: Data, kind: unknown, scope: unknown): Reply
	if typeof(kind) ~= "string" or not BOARDS[kind] or (scope ~= "global" and scope ~= "friends") then
		return { ok = false }
	end
	local boardKind = kind :: Leaderboards.BoardKind
	local now = os.time()
	local today = Calendar.day(now)
	local mine: number? = nil
	if boardKind == "weekly" then
		mine = data.weekly.points
	elseif boardKind == "daily" then
		mine = if data.daily.lastDay == today then data.daily.score else nil
	elseif data.ranked.games > 0 then
		mine = data.ranked.rating
	end
	local rows = if scope == "global" then Leaderboards.top(boardKind) else Leaderboards.friends(player, boardKind, mine)
	local canVisit = StadiumBridge.ready()
	for _, row in rows do
		row.hasStadium = canVisit
	end
	return {
		ok = true,
		board = {
			board = boardKind,
			scope = scope :: any,
			rows = rows,
			mine = mine,
			resetsIn = if boardKind == "weekly"
				then Calendar.secondsToNextWeek(now)
				elseif boardKind == "daily" then Calendar.secondsToNextDay(now)
				else Calendar.secondsToNextRankedSeason(now),
			note = if Profiles.isOffline() then "Leaderboards need DataStore access (they work in the live game)" else nil,
		},
	}
end

local function handleCall(player: Player, action: unknown, a: unknown, b: unknown): Reply
	if typeof(action) ~= "string" then
		return { ok = false }
	end
	if action == "board" then
		if not Net.allow(player, "board", 4, 0.5) then
			return { ok = false, message = "Slow down a little!" }
		end
	elseif not Net.allow(player, "progress", 8, 3) then
		return { ok = false, message = "Slow down a little!" }
	end
	Service.active(player)
	local profile = Profiles.get(player)
	if not profile then
		return { ok = false, message = "Still loading your progress…" }
	end
	local data = profile.data
	refresh(data, os.time())

	local reply: Reply
	if action == "snapshot" then
		push(player)
		return { ok = true }
	elseif action == "board" then
		return board(player, data, a, b)
	elseif action == "buy" then
		reply = buyItem(player, data, a)
	elseif action == "buyHelper" then
		reply = buyHelper(data, a)
	elseif action == "equip" then
		reply = equip(player, data, a)
	elseif action == "claim" then
		reply = claim(player, data, a, b)
	elseif action == "helper" then
		local ok, text = useHelper(player, if typeof(a) == "string" then a else "")
		return { ok = ok, message = text }
	elseif action == "visit" then
		if typeof(a) ~= "number" or a ~= math.floor(a) or a <= 0 or a > 2 ^ 53 then
			return { ok = false }
		end
		local ok, message = StadiumBridge.visit(player, a)
		return { ok = ok, message = message }
	else
		return { ok = false }
	end
	if reply.ok then
		Profiles.touch(player)
		push(player)
	end
	return reply
end

-- Robux products (called by Shop's ProcessReceipt) ---------------------------------------------
local function grantProduct(player: Player, productId: number): boolean
	local profile = Profiles.get(player)
	if not profile then
		return false
	end
	local data = profile.data
	refresh(data, os.time())
	for _, product in Settings.PRODUCTS do
		if product.id ~= 0 and product.id == productId then
			data.coins += product.coins or 0
			data.tokens.hint += product.hints or 0
			data.tokens.skip += product.skips or 0
			data.tokens.rarest += product.rarest or 0
			if product.premium then
				data.season.premium = true
			end
			return true
		end
	end
	local item = Catalog.byProductId(productId)
	if item then
		data.inventory[item.id] = true
		return true
	end
	return false
end

-- Start-up ----------------------------------------------------------------------------------------
export type StartOptions = {
	matchOf: (Player) -> Match.Match?,
}

function Service.start(options: StartOptions)
	matchOf = options.matchOf
	if Profiles.isOffline() then
		Leaderboards.disable()
	end
	Profiles.start()
	Passes.start()
	Leaderboards.start()
	Shop.start(grantProduct, function(player)
		notify(player, { kind = "purchase", title = "Thanks for your purchase!", body = "It's been added to your account." })
		push(player)
	end)

	Profiles.onLoaded(function(player: Player, profile: Profiles.Profile)
		if Profiles.isOffline() then
			Leaderboards.disable()
		end
		refresh(profile.data, os.time())
		catchUpUnlocks(player, profile.data)
		task.defer(push, player) -- after Main has made the leaderstats folder
		local today = Calendar.day(os.time())
		local streak = currentStreak(profile.data, today)
		if streak > 0 and profile.data.daily.lastDay ~= today then
			notify(player, { kind = "streak", title = `🔥 {streak}-day streak`, body = "Play today's Daily 7 to keep it alive!" })
		end
	end)

	task.spawn(function()
		while true do
			task.wait(PLAYTIME_TICK)
			for player in lastActive do
				if player.Parent then
					tickPlaytime(player)
				else
					lastActive[player] = nil
				end
			end
		end
	end)

	Passes.changed:Connect(function(player: Player, key: string)
		local profile = Profiles.get(player)
		if profile and key == "vip" then
			grantItem(player, profile.data, "title_vip", true)
			Profiles.touch(player)
		end
		push(player)
	end)

	CallFunction.OnServerInvoke = function(player: Player, action: unknown, a: unknown, b: unknown): Reply
		local ok, result = pcall(handleCall, player, action, a, b)
		if not ok then
			warn("[Fillion] progression call failed:", result)
			return { ok = false, message = "Something went wrong" }
		end
		return result
	end
end

return Service
