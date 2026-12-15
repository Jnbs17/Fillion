--!strict
--[[
	Hub: the progression screen, opened from the lobby.

	Tabs
	  Profile       level, XP, stats, this week's event, your passes
	  Daily         the Daily 7, your streak, today's three challenges
	  Ranked        your division and rating, and the Play Ranked button
	  Leaderboards  weekly / Daily 7 / ranked, global or friends, with Visit
	  Shop          coins, helpers, game passes and cosmetics
	  Pass          the season pass tiers (free and premium tracks)
	  Locker        everything you own: click to equip

	The screen only shows things and sends button presses. The server checks
	every buy, claim and equip (Progression/Service.luau).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local PTypes = require(Shared.Progression.Types)
local Settings = require(Shared.Progression.Settings)
local Catalog = require(Shared.Progression.Catalog)
local SeasonPass = require(Shared.Progression.SeasonPass)
local Playtime = require(Shared.Progression.Playtime)
local Ranked = require(Shared.Progression.Ranked)
local Kit = require(script.Parent.Parent.Kit)
local Responsive = require(script.Parent.Parent.Responsive)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Hub = {}

export type Reply = { ok: boolean, message: string?, board: PTypes.Board? }

export type Deps = {
	call: (action: string, a: any?, b: any?) -> Reply,
	toast: (text: string, color: Color3?) -> (),
	promptProduct: (productId: number) -> (),
	promptPass: (passId: number) -> (),
	play: (mode: string) -> (),
	userId: number,
}

export type Hub = {
	root: CanvasGroup,
	open: (tab: string?) -> (),
	close: () -> (),
	update: (snap: PTypes.Snapshot) -> (),
	isOpen: () -> boolean,
}

local TABS = {
	{ id = "profile", label = "Profile" },
	{ id = "daily", label = "Daily" },
	{ id = "ranked", label = "Ranked" },
	{ id = "boards", label = "Leaderboards" },
	{ id = "shop", label = "Shop" },
	{ id = "pass", label = "Season Pass" },
	{ id = "locker", label = "Locker" },
}

local KIND_LABEL: { [string]: string } = {
	title = "Titles",
	kit = "Kits",
	celebration = "Celebrations",
	effect = "Answer effects",
	cabinet = "Cabinet skins",
	stadium = "Stadium decorations",
	background = "Backgrounds",
	weather = "Weather",
	font = "Fonts",
}

local HELPER_ICON: { [string]: string } = { hint = "💡", skip = "⏭", rarest = "🌟" }

-- Button heights: taller on touch screens so they're easy to hit.
local BUTTON_H = if Responsive.touch then 48 else 40
local SMALL_BUTTON_H = if Responsive.touch then 44 else 36
local ROW_H = if Responsive.touch then 52 else 44

function Hub.color(hex: string?, fallback: Color3?): Color3
	if hex then
		local ok, c = pcall(Color3.fromHex, hex)
		if ok then
			return c
		end
	end
	return fallback or T.text
end
local hexColor = Hub.color

function Hub.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local d, h, m = s // 86400, (s % 86400) // 3600, (s % 3600) // 60
	if d > 0 then
		return `{d}d {h}h`
	elseif h > 0 then
		return `{h}h {m}m`
	end
	return `{math.max(1, m)}m`
end
local duration = Hub.duration

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	return (string.gsub(out, "^,", ""))
end
Hub.commas = commas

-- Small UI helpers -----------------------------------------------------------------
local function label(parent: Instance, text: string, size: number, color: Color3?, font: Font?, order: number?): TextLabel
	return Kit.text({
		Text = text,
		TextSize = size,
		TextColor3 = color or T.text,
		FontFace = font or F.body,
		RichText = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order or 0,
		Parent = parent,
	})
end

local function card(parent: Instance, order: number, accent: Color3?): Frame
	local c = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.panel2,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(18), Kit.stroke(accent or T.line, 1, if accent then 0.5 else 0.9), Kit.pad(16), Kit.list(Enum.FillDirection.Vertical, 8) })
	return c
end

local function row(parent: Instance, order: number, height: number?, gap: number?): Frame
	return make("Frame", {
		Size = UDim2.new(1, 0, 0, height or 0),
		AutomaticSize = if height then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.list(Enum.FillDirection.Horizontal, gap or 10, { VerticalAlignment = Enum.VerticalAlignment.Center, Wraps = height == nil }) })
end

local function bar(parent: Instance, fraction: number, color: Color3, order: number, height: number?)
	local track = make("Frame", {
		Size = UDim2.new(1, 0, 0, height or 10),
		BackgroundColor3 = T.edge,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner() })
	make("Frame", {
		Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = track,
	}, { Kit.corner() })
	return track
end

local function pill(parent: Instance, text: string, style: "primary" | "ghost" | "dark", width: number, order: number, onClick: (() -> ())?): TextButton
	local b = Kit.button(text, style)
	b.Size = UDim2.fromOffset(width, BUTTON_H)
	b.TextSize = 15
	b.LayoutOrder = order
	b.Parent = parent
	if onClick then
		b.Activated:Connect(function()
			onClick()
		end)
	end
	return b
end

-- What an item looks like on a card.
local function preview(parent: Instance, item: Catalog.Item)
	local box = make("Frame", {
		Size = UDim2.new(1, 0, 0, 64),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = parent,
	}, { Kit.corner(12) })
	if item.kind == "kit" then
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(40, 40),
			BackgroundColor3 = hexColor(item.color),
			BorderSizePixel = 0,
			Parent = box,
		}, { Kit.corner() })
	elseif item.kind == "title" then
		Kit.text({ Text = `“{item.name}”`, FontFace = F.heading, TextSize = 15, TextColor3 = T.gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	elseif item.kind == "cabinet" then
		local swatch = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = box }, {
			Kit.corner(12),
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(hexColor(item.top), hexColor(item.bottom)) }),
		})
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(0.6, 0, 0, 3), BackgroundColor3 = hexColor(item.led), BorderSizePixel = 0, Parent = swatch }, { Kit.corner() })
		Kit.text({ Text = "🏆", TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = swatch })
	elseif item.kind == "background" then
		make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hexColor(item.tint), BackgroundTransparency = 0.55, BorderSizePixel = 0, Parent = box }, { Kit.corner(12) })
		Kit.text({ Text = "🏟️", TextSize = 30, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	elseif item.kind == "font" then
		local ok, font = pcall(function()
			return Font.fromEnum((Enum.Font :: any)[item.fontName or "BuilderSans"])
		end)
		Kit.text({ Text = "Aa Fillion", FontFace = if ok then font else F.heading, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	elseif item.kind == "weather" then
		local e = if item.emoji and item.emoji ~= "" then `{item.emoji} {item.emoji} {item.emoji}` else "☀️"
		Kit.text({ Text = e, TextSize = 22, TextColor3 = hexColor(item.color, T.text), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	elseif item.kind == "stadium" then
		Kit.text({ Text = "🏟️", TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	else
		local emoji = if item.emoji and item.emoji ~= "" then item.emoji else "●"
		Kit.text({ Text = emoji, TextSize = 32, TextColor3 = hexColor(item.color, T.lime), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = box })
	end
end

-- How to get an item, in words.
local function themeName(id: string): string?
	for _, theme in SeasonPass.THEMES do
		if theme.id == id then
			return theme.name
		end
	end
	return nil
end

local function howToGet(item: Catalog.Item): string
	if item.free then
		return "Free"
	elseif item.level then
		return `Reach level {item.level}`
	elseif item.coins then
		return `{commas(item.coins)} coins`
	elseif item.productId then
		return `R$ {item.robux or "?"}`
	elseif item.vip then
		return "VIP pass"
	elseif item.event then
		return "Limited event trophy"
	elseif item.season then
		local theme = if item.theme then themeName(item.theme) else nil
		return if theme then `{theme} season reward` else "Season pass reward"
	elseif item.playtime then
		return "Playtime reward"
	elseif item.invites then
		return `Invite {item.invites} friend{if item.invites == 1 then "" else "s"}`
	end
	return ""
end

local function rewardText(r: SeasonPass.Reward): string
	if r.kind == "coins" then
		return `🪙 {r.amount} coins`
	elseif r.kind == "hints" then
		return `💡 {r.amount} hint{if r.amount == 1 then "" else "s"}`
	elseif r.kind == "skips" then
		return `⏭ {r.amount} skip{if r.amount == 1 then "" else "s"}`
	elseif r.kind == "rarest" then
		return `🌟 {r.amount} Golden Answer{if r.amount == 1 then "" else "s"}`
	end
	local item = Catalog.get(r.id or "")
	return if item then `✨ {item.name}` else "Reward"
end

-- Build --------------------------------------------------------------------------------
function Hub.build(parent: Instance, deps: Deps): Hub
	local root = make("CanvasGroup", {
		Name = "Hub",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	})
	Responsive.fit(root)
	local dim = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = root,
	})
	Responsive.bleed(dim)
	local panel = Kit.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.9),
		BackgroundTransparency = 0.08,
		Parent = root,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(1000, 680), Parent = panel })
	panel.Active = true -- clicks on the panel don't fall through and close it

	-- tabs
	local tabBar = make("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 18),
		Size = UDim2.new(1, -90, 0, ROW_H),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { Kit.list(Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
	local close = Kit.button("✕", "dark")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 18)
	close.Size = UDim2.fromOffset(ROW_H, ROW_H)
	close.Parent = panel

	local content = make("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 32 + ROW_H),
		Size = UDim2.new(1, -40, 1, -(48 + ROW_H)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = if Responsive.touch then 4 else 6,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollBarImageColor3 = T.edge,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { Kit.list(Enum.FillDirection.Vertical, 12), Kit.pad(2, 10, 12, 2) })

	local snap: PTypes.Snapshot? = nil
	local currentTab = "profile"
	local opened = false
	local tabButtons: { [string]: TextButton } = {}
	local boardKind = "weekly"
	local boardScope = "global"
	local renderToken = 0

	local function clear()
		renderToken += 1
		Kit.clear(content)
		content.CanvasPosition = Vector2.zero
	end

	local function act(action: string, a: any?, b: any?)
		task.spawn(function()
			local reply = deps.call(action, a, b)
			if reply.message then
				deps.toast(reply.message, if reply.ok then T.good else T.warn)
			end
		end)
	end

	local function loadingLabel()
		label(content, "Loading your progress…", 18, T.muted)
	end

	-- Profile ----------------------------------------------------------------------
	local function renderProfile(s: PTypes.Snapshot)
		local top = card(content, 1, T.lime)
		local title = Catalog.get(s.equipped.title or "")
		label(top, `<b>LEVEL {s.level}</b>{if title then `   <font color="#FFCD46">“{title.name}”</font>` else ""}`, 30, T.text, F.display, 1)
		if s.xpNeeded > 0 then
			bar(top, s.xpInto / s.xpNeeded, T.lime, 2, 12)
			label(top, `{commas(s.xpInto)} / {commas(s.xpNeeded)} XP to level {s.level + 1}`, 15, T.muted, F.body, 3)
		else
			label(top, "Max level. Legend.", 15, T.gold, F.body, 3)
		end
		local stats = row(top, 4, 56, 24)
		for i, pair in { { "Rounds", s.stats.rounds }, { "Wins", s.stats.wins }, { "Right answers", s.stats.correct }, { "World Crown trophies", s.stats.worldCups }, { "Coins", s.coins } } do
			local cell = make("Frame", { Size = UDim2.fromOffset(150, 56), BackgroundTransparency = 1, LayoutOrder = i, Parent = stats }, { Kit.list(Enum.FillDirection.Vertical, 2) })
			label(cell, commas(pair[2] :: number), 24, T.lime, F.display, 1)
			label(cell, pair[1] :: string, 13, T.muted, F.heading, 2)
		end
		if s.offline then
			label(top, "Studio test: progress isn't saved. Turn on API access in Game Settings > Security to test saving.", 13, T.warn, F.body, 5)
		end

		local ev = s.event
		local evCard = card(content, 2, hexColor(ev.color))
		label(evCard, `{ev.emoji}  <b>{string.upper(ev.name)}</b>   <font color="#96A0B6">this week</font>`, 20, hexColor(ev.color), F.heading, 1)
		label(evCard, `{ev.blurb} XP x{ev.xp} all week.`, 15, T.muted, F.body, 2)
		bar(evCard, ev.rounds / ev.goal, hexColor(ev.color), 3)
		label(evCard, if ev.done then `Done! You won the limited trophy: <b>{ev.rewardName}</b>` else `Finish {ev.goal} rounds this week for the limited trophy <b>{ev.rewardName}</b>  ·  {math.min(ev.rounds, ev.goal)}/{ev.goal}`, 15, T.text, F.body, 4)

		local passCard = card(content, 3)
		label(passCard, "<b>GAME PASSES</b>", 16, T.muted, F.heading, 1)
		local order = 2
		for key, pass in Settings.PASSES do
			if not pass.hidden then
				local owned = s.passes[key] == true
				label(passCard, `{if owned then "✅" else "▫️"}  <b>{pass.name}</b>  <font color="#96A0B6">{pass.perks}</font>`, 15, T.text, F.body, order)
				order += 1
			end
		end
	end

	-- Daily --------------------------------------------------------------------------
	local function renderDaily(s: PTypes.Snapshot)
		local top = card(content, 1, T.lime)
		label(top, "📅  <b>DAILY 7</b>", 24, T.lime, F.display, 1)
		label(top, "Seven clues, the same for everyone today. One go each. No hints or skips.", 16, T.muted, F.body, 2)
		local r = row(top, 3, ROW_H)
		if s.dailyDone then
			label(r, if s.dailyScore then `Today's score: <b>{s.dailyScore}</b>. New clues at midnight UTC.` else "Started today. New clues at midnight UTC.", 16, T.text, F.body, 1).Size = UDim2.new(1, 0, 0, 0)
		else
			pill(r, "PLAY DAILY 7", "primary", 200, 1, function()
				deps.play("daily")
			end)
		end

		local streakCard = card(content, 2, T.warn)
		label(streakCard, `🔥  <b>{s.streak}-DAY STREAK</b>   <font color="#96A0B6">best {s.bestStreak}</font>`, 22, T.warn, F.display, 1)
		label(streakCard, "Finish the Daily 7 every day to keep it. Longer streaks pay more coins, and every 7th day adds a free hint.", 15, T.muted, F.body, 2)
		local days = row(streakCard, 3, 64, 8)
		for i, coins in Settings.STREAK_COINS do
			local reached = s.streak % #Settings.STREAK_COINS >= i or (s.streak > 0 and s.streak % #Settings.STREAK_COINS == 0)
			local cell = make("Frame", {
				Size = UDim2.fromOffset(78, 60),
				BackgroundColor3 = if reached then T.warn else T.bg,
				BackgroundTransparency = if reached then 0.2 else 0.4,
				BorderSizePixel = 0,
				LayoutOrder = i,
				Parent = days,
			}, { Kit.corner(12), Kit.list(Enum.FillDirection.Vertical, 0, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }) })
			label(cell, `Day {i}`, 12, if reached then T.ink else T.muted, F.heading, 1).TextXAlignment = Enum.TextXAlignment.Center
			label(cell, `🪙{coins}`, 15, if reached then T.ink else T.text, F.heading, 2).TextXAlignment = Enum.TextXAlignment.Center
		end

		local pt = s.playtime
		local ptCard = card(content, 4, T.mint)
		label(ptCard, `🎁  <b>PLAYTIME REWARDS</b>   <font color="#96A0B6">{pt.seconds // 60} min played today</font>`, 20, T.mint, F.heading, 1)
		label(ptCard, "Every minute you play today counts (resets at midnight UTC). Minutes are saved, so leaving never loses them.", 14, T.muted, F.body, 2)
		local rewardsGrid = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, Parent = ptCard }, {
			make("UIGridLayout", { CellSize = UDim2.fromOffset(132, 62), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i, m in Playtime.MILESTONES do
			local got = i <= pt.reached
			local cell = make("Frame", { BackgroundColor3 = if got then T.mint else T.bg, BackgroundTransparency = if got then 0.15 else 0.4, BorderSizePixel = 0, LayoutOrder = i, Parent = rewardsGrid }, {
				Kit.corner(12),
				Kit.pad(6),
				Kit.list(Enum.FillDirection.Vertical, 2, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			})
			label(cell, `{if got then "✅ " else ""}{m.minutes} min`, 13, if got then T.ink else T.muted, F.heading, 1).TextXAlignment = Enum.TextXAlignment.Center
			local t = label(cell, rewardText(m.reward), 13, if got then T.ink else T.text, F.bodyBold, 2)
			t.TextXAlignment = Enum.TextXAlignment.Center
			t.TextTruncate = Enum.TextTruncate.AtEnd
		end

		local ch = card(content, 3)
		label(ch, "<b>TODAY'S CHALLENGES</b>", 16, T.muted, F.heading, 1)
		for i, c in s.challenges do
			label(ch, `{if c.done then "✅" else "🎯"}  <b>{c.text}</b>   <font color="#96A0B6">+{c.coins} coins · +{c.xp} XP</font>`, 16, T.text, F.body, i * 2)
			bar(ch, c.progress / c.goal, if c.done then T.good else T.lime, i * 2 + 1, 8)
		end
	end

	-- Ranked ----------------------------------------------------------------------------
	local function renderRanked(s: PTypes.Snapshot)
		local rk = s.ranked
		local color = hexColor(rk.divisionColor)
		local top = card(content, 1, color)
		label(top, `🏅  <b>{string.upper(rk.division)}</b>`, 28, color, F.display, 1)
		label(top, `{rk.rating} rating  ·  {rk.games} games  ·  {rk.wins} wins this season`, 16, T.muted, F.body, 2)
		local _, index = Ranked.division(rk.rating)
		local nextDiv = Ranked.DIVISIONS[index + 1]
		if nextDiv then
			local cur = Ranked.DIVISIONS[index]
			bar(top, (rk.rating - cur.min) / (nextDiv.min - cur.min), color, 3)
			label(top, `{nextDiv.min - rk.rating} rating to {nextDiv.name}`, 14, T.muted, F.body, 4)
		end
		local r = row(top, 5, ROW_H)
		if not rk.available then
			label(r, "Ranked is off in private servers.", 16, T.warn, F.body, 1)
		elseif not rk.unlocked then
			label(r, `🔒 Ranked opens at level {rk.minLevel}. You're level {s.level}.`, 16, T.warn, F.body, 1)
		else
			pill(r, "PLAY RANKED", "primary", 200, 1, function()
				deps.play("ranked")
			end)
		end
		local info = card(content, 2)
		label(info, "<b>HOW IT WORKS</b>", 16, T.muted, F.heading, 1)
		label(info, "Online rounds against other ranked players. Beat players rated above you to climb faster. No hints or skips. Leaving a round early counts as a loss. Ratings ease halfway back to 1000 each season.", 15, T.text, F.body, 2)
		local divs = row(info, 3, nil, 8)
		for i, d in Ranked.DIVISIONS do
			local chip = Kit.chip(`{d.name}  {d.min}+`, hexColor(d.color), d.name == rk.division)
			chip.LayoutOrder = i
			chip.Parent = divs
		end
	end

	-- Leaderboards ------------------------------------------------------------------------
	local function renderBoards()
		local token = renderToken
		local controls = row(content, 1, nil, 8)
		for i, pair in { { "weekly", "This week" }, { "daily", "Daily 7" }, { "ranked", "Ranked" } } do
			local id = pair[1]
			pill(controls, pair[2], if boardKind == id then "primary" else "dark", 120, i, function()
				boardKind = id
				clear()
				renderBoards()
			end)
		end
		make("Frame", { Size = UDim2.fromOffset(20, 1), BackgroundTransparency = 1, LayoutOrder = 4, Parent = controls })
		for i, pair in { { "global", "🌍 Global" }, { "friends", "👥 Friends" } } do
			local id = pair[1]
			pill(controls, pair[2], if boardScope == id then "primary" else "dark", 120, 4 + i, function()
				boardScope = id
				clear()
				renderBoards()
			end)
		end
		local status = label(content, "Loading…", 15, T.muted, F.body, 2)
		task.spawn(function()
			local reply = deps.call("board", boardKind, boardScope)
			if token ~= renderToken or not reply.board then
				if token == renderToken then
					status.Text = reply.message or "Couldn't load the leaderboard"
				end
				return
			end
			local b = reply.board
			local unit = if b.board == "ranked" then "rating" else "pts"
			status.Text = `{if b.mine then `You: <b>{commas(b.mine)} {unit}</b>  ·  ` else ""}Resets in {duration(b.resetsIn or 0)}{if b.note then `\n{b.note}` else ""}`
			local list = card(content, 3)
			if #b.rows == 0 then
				label(list, if boardScope == "friends" then "None of your friends are on this board yet. Invite them!" else "Nobody yet. Be the first!", 16, T.muted, F.body, 1)
			end
			for i, entry in b.rows do
				local line = make("Frame", { Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 1, LayoutOrder = i, Parent = list })
				local isMe = entry.userId == deps.userId
				local medal = if entry.rank == 1 then "🥇" elseif entry.rank == 2 then "🥈" elseif entry.rank == 3 then "🥉" else `#{entry.rank}`
				Kit.text({ Text = medal, FontFace = F.heading, TextSize = 16, TextColor3 = T.muted, Size = UDim2.new(0, 44, 1, 0), Parent = line })
				local av = Kit.avatar(entry.userId, entry.name, 34, if isMe then T.lime else nil)
				av.AnchorPoint = Vector2.new(0, 0.5)
				av.Position = UDim2.new(0, 48, 0.5, 0)
				av.Parent = line
				Kit.text({ Text = entry.name, FontFace = F.bodyBold, TextSize = 16, TextColor3 = if isMe then T.lime else T.text, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(94, 0), Size = UDim2.new(1, -330, 1, 0), Parent = line })
				Kit.text({ Text = `{commas(entry.value)} {unit}`, FontFace = F.heading, TextSize = 16, TextColor3 = T.lime, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -120, 0, 0), Size = UDim2.new(0, 110, 1, 0), Parent = line })
				if entry.hasStadium and not isMe then
					local visit = Kit.button("🏟️ Visit", "dark")
					visit.TextSize = 14
					visit.AnchorPoint = Vector2.new(1, 0.5)
					visit.Position = UDim2.new(1, 0, 0.5, 0)
					visit.Size = UDim2.fromOffset(104, SMALL_BUTTON_H)
					visit.Parent = line
					local target = entry.userId
					visit.Activated:Connect(function()
						task.spawn(function()
							local reply2 = deps.call("visit", target)
							if reply2.ok then
								root.Visible = false
								opened = false
							elseif reply2.message then
								deps.toast(reply2.message, T.warn)
							end
						end)
					end)
				end
			end
		end)
	end

	-- Shop ------------------------------------------------------------------------------
	local function itemGrid(parent: Instance, order: number): Frame
		return make("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = parent,
		}, { make("UIGridLayout", { CellSize = UDim2.fromOffset(168, 178 + (SMALL_BUTTON_H - 36)), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
	end

	local function tile(grid: Instance, order: number, accent: Color3?): Frame
		return make("Frame", {
			BackgroundColor3 = T.panel2,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = grid,
		}, { Kit.corner(14), Kit.stroke(accent or T.line, 1, if accent then 0.3 else 0.9), Kit.pad(10), Kit.list(Enum.FillDirection.Vertical, 6) })
	end

	local function robuxButton(parent: Instance, robux: number, productId: number, order: number, isPass: boolean?)
		local b = pill(parent, if productId == 0 then "Not on sale yet" else `R$ {robux}`, if productId == 0 then "dark" else "primary", 148, order, function()
			if productId == 0 then
				deps.toast("Not on sale yet: add its id in Settings.luau", T.warn)
			elseif isPass then
				deps.promptPass(productId)
			else
				deps.promptProduct(productId)
			end
		end)
		b.Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H)
	end

	local function renderShop(s: PTypes.Snapshot)
		label(content, `🪙 <b>{commas(s.coins)}</b> coins     💡 <b>{s.tokens.hint}</b> hints     ⏭ <b>{s.tokens.skip}</b> skips     🌟 <b>{s.tokens.rarest}</b> Golden Answers`, 20, T.text, F.heading, 1)

		local helpers = card(content, 2)
		label(helpers, "<b>HELPERS</b>  <font color=\"#96A0B6\">Hint: position, nation and first letter of a right answer (solo and online). Skip: a new clue (solo). Golden Answer: locks in the rarest right answer for you (solo and online). One of each per round. Never in Ranked or the Daily 7.</font>", 15, T.text, F.body, 1)
		local hGrid = itemGrid(helpers, 2)
		local o = 0
		for _, key in { "hint", "skip", "rarest" } do
			local rule = Settings.HELPERS[key]
			o += 1
			local t = tile(hGrid, o, if key == "rarest" then T.gold else nil)
			Kit.text({ Text = HELPER_ICON[key] or "✨", TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 1, Parent = t })
			label(t, `<b>+1 {rule.name}</b>`, 15, T.text, F.body, 2)
			pill(t, `🪙 {rule.coins}`, "dark", 148, 3, function()
				act("buyHelper", key)
			end).Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H)
		end
		for _, key in { "hints_pack", "skips_pack", "golden_pack" } do
			local product = Settings.PRODUCTS[key]
			o += 1
			local t = tile(hGrid, o)
			Kit.text({ Text = if product.hints then `💡x{product.hints}` elseif product.skips then `⏭x{product.skips}` else `🌟x{product.rarest}`, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 1, Parent = t })
			label(t, `<b>{product.name}</b>`, 15, T.text, F.body, 2)
			robuxButton(t, product.robux, product.id, 3)
		end

		local coinsCard = card(content, 3, T.gold)
		label(coinsCard, "<b>COINS</b>  <font color=\"#96A0B6\">Earned from every round. Top up here.</font>", 15, T.text, F.body, 1)
		local cGrid = itemGrid(coinsCard, 2)
		for i, key in { "coins_small", "coins_medium", "coins_large" } do
			local product = Settings.PRODUCTS[key]
			local t = tile(cGrid, i, T.gold)
			Kit.text({ Text = `🪙 {commas(product.coins or 0)}`, FontFace = F.display, TextSize = 22, TextColor3 = T.gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 56), LayoutOrder = 1, Parent = t })
			label(t, `<b>{product.name}</b>`, 15, T.text, F.body, 2)
			robuxButton(t, product.robux, product.id, 3)
		end

		local passesCard = card(content, 4, T.violet)
		label(passesCard, "<b>GAME PASSES</b>  <font color=\"#96A0B6\">Buy once, keep forever.</font>", 15, T.text, F.body, 1)
		local pGrid = itemGrid(passesCard, 2)
		local pi = 0
		for key, pass in Settings.PASSES do
			if not pass.hidden then
				pi += 1
				local t = tile(pGrid, pi, T.violet)
				label(t, `<b>{pass.name}</b>`, 16, T.text, F.heading, 1)
				label(t, pass.perks, 13, T.muted, F.body, 2)
				if s.passes[key] then
					label(t, "✅ Owned", 15, T.good, F.heading, 3)
				else
					robuxButton(t, pass.robux, pass.id, 3, true)
				end
			end
		end

		local cosCard = card(content, 5)
		label(cosCard, "<b>COSMETICS</b>  <font color=\"#96A0B6\">Show off in every match.</font>", 15, T.text, F.body, 1)
		local owned: { [string]: boolean } = {}
		for _, id in s.inventory do
			owned[id] = true
		end
		local grid = itemGrid(cosCard, 2)
		local n = 0
		for _, item in Catalog.items do
			local forSale = item.coins ~= nil or item.productId ~= nil
			if forSale and (item.kind ~= "stadium" or Settings.STADIUM_EXTRAS_ENABLED) then
				n += 1
				local t = tile(grid, n)
				preview(t, item)
				label(t, `<b>{item.name}</b>  <font color="#96A0B6">{string.lower(KIND_LABEL[item.kind] or item.kind)}</font>`, 13, T.text, F.body, 2)
				if owned[item.id] then
					label(t, "✅ Owned", 14, T.good, F.heading, 3)
				elseif item.coins then
					local id = item.id
					pill(t, `🪙 {commas(item.coins)}`, "dark", 148, 3, function()
						act("buy", id)
					end).Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H)
				else
					robuxButton(t, item.robux or 0, item.productId or 0, 3)
				end
			end
		end
	end

	-- Season pass --------------------------------------------------------------------------
	local function renderPass(s: PTypes.Snapshot)
		local se = s.season
		local theme = SeasonPass.theme(se.number)
		local top = card(content, 1, hexColor(theme.color))
		label(top, `{theme.emoji}  <b>SEASON {se.number}: {string.upper(theme.name)}</b>   <font color="#96A0B6">ends in {duration(se.endsIn)}</font>`, 24, T.text, F.display, 1)
		label(top, theme.blurb, 15, hexColor(theme.color), F.bodyBold, 2)
		local into = se.seasonXp - se.tier * se.xpPerTier
		if se.tier < se.tiers then
			bar(top, into / se.xpPerTier, hexColor(theme.color), 3, 12)
			label(top, `Tier {se.tier} of {se.tiers}  ·  {into} / {se.xpPerTier} XP to the next tier. All XP counts.`, 15, T.muted, F.body, 4)
		else
			label(top, "Every tier done this season!", 15, T.gold, F.body, 4)
		end
		local r = row(top, 5, ROW_H)
		if se.premium then
			label(r, "✅ Premium track unlocked this season", 16, T.good, F.heading, 1)
		else
			local product = Settings.PRODUCTS.season_premium
			local b = pill(r, if product.id == 0 then "Premium: not on sale yet" else `Unlock premium  ·  R$ {product.robux}`, "primary", 300, 1, function()
				if product.id == 0 then
					deps.toast("Not on sale yet: add its id in Settings.luau", T.warn)
				else
					deps.promptProduct(product.id)
				end
			end)
			b.Size = UDim2.fromOffset(300, BUTTON_H)
		end

		local list = card(content, 2)
		for tier = 1, se.tiers do
			local free, premium = SeasonPass.rewards(tier, se.number)
			local reached = se.tier >= tier
			local line = make("Frame", { Size = UDim2.new(1, 0, 0, ROW_H), BackgroundTransparency = 1, LayoutOrder = tier, Parent = list })
			Kit.text({ Text = `{tier}`, FontFace = F.display, TextSize = 20, TextColor3 = if reached then T.lime else T.muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(0, 40, 1, 0), Parent = line })
			local function side(x: number, reward: SeasonPass.Reward, track: string, claimed: boolean, allowed: boolean)
				local holder = make("Frame", { Position = UDim2.new(x, if x == 0 then 48 else 4, 0, 2), Size = UDim2.new(0.5, -52, 1, -4), BackgroundColor3 = if track == "premium" then T.violet else T.bg, BackgroundTransparency = 0.75, BorderSizePixel = 0, Parent = line }, { Kit.corner(10) })
				Kit.text({ Text = rewardText(reward), TextSize = 14, FontFace = F.bodyBold, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -110, 1, 0), Parent = holder })
				local text, style: "primary" | "dark" = "🔒", "dark"
				if claimed then
					text = "✅"
				elseif reached and allowed then
					text, style = "Claim", "primary"
				end
				local b = Kit.button(text, style)
				b.TextSize = 14
				b.AnchorPoint = Vector2.new(1, 0.5)
				b.Position = UDim2.new(1, -4, 0.5, 0)
				b.Size = UDim2.fromOffset(90, SMALL_BUTTON_H - 4)
				b.Parent = holder
				if text == "Claim" then
					b.Activated:Connect(function()
						act("claim", tier, track)
					end)
				end
			end
			side(0, free, "free", table.find(se.claimedFree, tier) ~= nil, true)
			side(0.5, premium, "premium", table.find(se.claimedPremium, tier) ~= nil, se.premium)
		end
	end

	-- Locker ------------------------------------------------------------------------------
	local function renderLocker(s: PTypes.Snapshot)
		local owned: { [string]: boolean } = {}
		for _, id in s.inventory do
			owned[id] = true
		end
		local order = 0
		for _, kind in Catalog.KINDS do
			if kind == "stadium" and not Settings.STADIUM_EXTRAS_ENABLED then
				continue
			end
			order += 1
			local section = card(content, order)
			label(section, `<b>{string.upper(KIND_LABEL[kind] or kind)}</b>`, 16, T.muted, F.heading, 1)
			local grid = itemGrid(section, 2)
			local n = 0
			for _, item in Catalog.items do
				if item.kind ~= kind then
					continue
				end
				n += 1
				local isOwned = owned[item.id] == true
				local equipped = s.equipped[kind] == item.id
				local t = tile(grid, if isOwned then n else n + 1000, if equipped then T.lime else nil)
				preview(t, item)
				label(t, `<b>{item.name}</b>`, 14, if isOwned then T.text else T.muted, F.body, 2)
				if equipped then
					label(t, "✅ Equipped", 14, T.lime, F.heading, 3)
				elseif isOwned then
					local id = item.id
					pill(t, "Equip", "dark", 148, 3, function()
						act("equip", id)
					end).Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H)
				else
					label(t, `🔒 {howToGet(item)}`, 13, T.muted, F.body, 3)
				end
			end
		end
	end

	-- Tabs ---------------------------------------------------------------------------------
	local function render()
		clear()
		for id, b in tabButtons do
			local active = id == currentTab
			b.BackgroundColor3 = if active then T.lime else T.glass
			b.TextColor3 = if active then T.ink else T.text
			b.BackgroundTransparency = if active then 0 else 0.15
		end
		if currentTab == "boards" then
			renderBoards()
			return
		end
		local s = snap
		if not s then
			loadingLabel()
			return
		end
		if currentTab == "profile" then
			renderProfile(s)
		elseif currentTab == "daily" then
			renderDaily(s)
		elseif currentTab == "ranked" then
			renderRanked(s)
		elseif currentTab == "shop" then
			renderShop(s)
		elseif currentTab == "pass" then
			renderPass(s)
		elseif currentTab == "locker" then
			renderLocker(s)
		end
	end

	for i, tab in TABS do
		local b = Kit.button(tab.label, "dark")
		b.Size = UDim2.fromOffset(if #tab.label > 8 then 140 else 100, BUTTON_H)
		b.TextSize = 15
		b.LayoutOrder = i
		b.Parent = tabBar
		tabButtons[tab.id] = b
		b.Activated:Connect(function()
			currentTab = tab.id
			render()
		end)
	end

	local function closeHub()
		opened = false
		Kit.show(root, false)
	end
	close.Activated:Connect(closeHub)
	dim.Activated:Connect(closeHub)

	-- Phones: the panel fills nearly the whole (safe) screen.
	Responsive.watch(function()
		panel.Size = if Responsive.compact then UDim2.new(1, -12, 1, -12) else UDim2.fromScale(0.94, 0.9)
	end)

	return {
		root = root,
		open = function(tab: string?)
			currentTab = tab or currentTab
			opened = true
			Kit.show(root, true)
			render()
		end,
		close = closeHub,
		update = function(s: PTypes.Snapshot)
			snap = s
			-- re-draw the open tab (leaderboards fetch on their own)
			if opened and currentTab ~= "boards" then
				local y = content.CanvasPosition
				render()
				task.defer(function()
					content.CanvasPosition = y
				end)
			end
		end,
		isOpen = function()
			return opened
		end,
	}
end

return Hub
