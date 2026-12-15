--!strict
--[[
	Progression on the player's screen.

	* lobby: your level, coins and streak (top right), this week's event,
	  and buttons for the Daily 7, Ranked and the Hub
	* the Hub (Hub.luau)
	* in a round: Hint and Skip buttons (when the mode allows them)
	* toasts for level ups, rewards and streaks
	* your cosmetics: answer effect on lock-in, celebration when you win,
	  trophy cabinet skin, background colour grade, weather and font
	* playtime rewards: a countdown in the lobby, and a reminder when you
	  open the Roblox menu (the usual way out) if a reward is close.
	  Roblox doesn't let a game stop someone closing it, so this is the
	  last moment we can show anything.

	Everything here only shows things. The server decides.
]]

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local StarterGui = game:GetService("StarterGui")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local PTypes = require(Shared.Progression.Types)
local Settings = require(Shared.Progression.Settings)
local Catalog = require(Shared.Progression.Catalog)
local Playtime = require(Shared.Progression.Playtime)
local Kit = require(script.Parent.Parent.Kit)
local Responsive = require(script.Parent.Parent.Responsive)
local Cabinet = require(script.Parent.Parent.Cabinet)
local Hub = require(script.Parent.Hub)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Controller = {}

export type Context = {
	gui: ScreenGui,
	lobbyRoot: GuiObject,
	hudRoot: GuiObject,
}

export type Api = {
	toast: (title: string, color: Color3?, body: string?) -> (),
	openHub: (tab: string?) -> (),
}

function Controller.start(ctx: Context): Api
	local player = Players.LocalPlayer
	local gui = ctx.gui

	local progress = ReplicatedStorage:WaitForChild("FillionProgress")
	local SnapshotEvent = progress:WaitForChild("Snapshot") :: RemoteEvent
	local NoticeEvent = progress:WaitForChild("Notice") :: RemoteEvent
	local CallFunction = progress:WaitForChild("Call") :: RemoteFunction
	local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
	local StateEvent = remotes:WaitForChild("State") :: RemoteEvent
	local ResultEvent = remotes:WaitForChild("AnswerResult") :: RemoteEvent
	local RequestEvent = remotes:WaitForChild("Request") :: RemoteEvent

	local snap: PTypes.Snapshot? = nil

	local function call(action: string, a: any?, b: any?): Hub.Reply
		local ok, result = pcall(function()
			return CallFunction:InvokeServer(action, a, b)
		end)
		if ok and typeof(result) == "table" then
			return result :: Hub.Reply
		end
		return { ok = false, message = "Couldn't reach the server" }
	end

	-- Toasts, banners and pop-ups sit on their own scaled layer above every screen.
	local layer = make("Frame", { Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 40, Parent = gui })
	Responsive.fit(layer)

	-- Toasts -------------------------------------------------------------------------
	local toasts = make("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(460, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = layer,
	}, { Kit.list(Enum.FillDirection.Vertical, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local toastCount = 0

	local function toast(title: string, color: Color3?, body: string?)
		toastCount += 1
		local box = make("Frame", {
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundColor3 = T.glass,
			BackgroundTransparency = 0.08,
			BorderSizePixel = 0,
			LayoutOrder = toastCount,
			ZIndex = 40,
			Parent = toasts,
		}, {
			Kit.corner(16),
			Kit.stroke(color or T.lime, 1.5, 0.2),
			Kit.pad(10, 18),
			Kit.list(Enum.FillDirection.Vertical, 2, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			make("UISizeConstraint", { MaxSize = Vector2.new(460, math.huge) }),
		})
		Kit.text({ Text = title, FontFace = F.heading, TextSize = 18, TextColor3 = color or T.text, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1, ZIndex = 41, Parent = box })
		if body and body ~= "" then
			local b = Kit.text({ Text = body, TextSize = 14, TextColor3 = T.muted, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2, ZIndex = 41, Parent = box })
			make("UISizeConstraint", { MaxSize = Vector2.new(420, math.huge), Parent = b })
		end
		Kit.pop(box, 0.85)
		task.delay(if body then 4.5 else 3, function()
			if box.Parent then
				Kit.tween(box, 0.25, { BackgroundTransparency = 1 })
				task.wait(0.25)
				box:Destroy()
			end
		end)
		-- keep the stack short
		local children: { Frame } = {}
		for _, c in toasts:GetChildren() do
			if c:IsA("Frame") then
				table.insert(children, c)
			end
		end
		if #children > 4 then
			table.sort(children, function(a: Frame, b: Frame)
				return a.LayoutOrder < b.LayoutOrder
			end)
			children[1]:Destroy()
		end
	end

	local function promptProduct(id: number)
		if id == 0 then
			toast("Not on sale yet", T.warn)
			return
		end
		MarketplaceService:PromptProductPurchase(player, id)
	end
	local function promptPass(id: number)
		if id == 0 then
			toast("Not on sale yet", T.warn)
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, id)
	end
	-- Fanfare for passes (VIP, Double Coins, stadiums). Developer products get
	-- theirs from the server's "purchase" notice, once the item is granted.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who: Player, _passId: number, purchased: boolean)
		if who == player and purchased then
			Kit.purchase()
		end
	end)

	-- Hub ------------------------------------------------------------------------------
	local hub = Hub.build(gui, {
		call = call,
		toast = function(text, color)
			toast(text, color)
		end,
		promptProduct = promptProduct,
		promptPass = promptPass,
		play = function(mode)
			RequestEvent:FireServer(mode)
		end,
		userId = player.UserId,
	})

	-- Lobby: status bar (top right) --------------------------------------------------------
	local lobbyRoot = ctx.lobbyRoot
	local bar = make("Frame", {
		Name = "ProgressBar",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 24),
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = lobbyRoot,
	}, { Kit.list(Enum.FillDirection.Horizontal, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }) })

	local function statPill(order: number, width: number): (Frame, TextLabel)
		local p = make("Frame", {
			Size = UDim2.fromOffset(width, 44),
			BackgroundColor3 = T.glass,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = bar,
		}, { Kit.corner(), Kit.stroke(T.line, 1, 0.88) })
		local t = Kit.text({ Text = "…", RichText = true, FontFace = F.heading, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = p })
		return p, t
	end
	local levelPill, levelText = statPill(1, 150)
	local xpTrack = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -36, 0, 4), BackgroundColor3 = T.edge, BorderSizePixel = 0, Parent = levelPill }, { Kit.corner() })
	local xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.lime, BorderSizePixel = 0, Parent = xpTrack }, { Kit.corner() })
	levelText.Position = UDim2.fromOffset(0, -3)
	local _, coinsText = statPill(2, 120)
	local _, streakText = statPill(3, 86)
	local hubButton = Kit.button("☰  HUB", "primary")
	hubButton.Size = UDim2.fromOffset(110, 48)
	hubButton.TextSize = 16
	hubButton.LayoutOrder = 4
	hubButton.Parent = bar
	hubButton.Activated:Connect(function()
		hub.open("profile")
	end)

	-- this week's event, under the bar
	local eventChip = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 80),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Text = "",
		RichText = true,
		FontFace = F.heading,
		TextSize = 14,
		TextColor3 = T.text,
		AutoButtonColor = false,
		Visible = false,
		Parent = lobbyRoot,
	}, { Kit.corner(), Kit.pad(0, 14) })
	local eventStroke = Kit.stroke(T.gold, 1, 0.4)
	eventStroke.Parent = eventChip
	eventChip.Activated:Connect(function()
		hub.open("profile")
	end)

	-- playtime reward countdown, under the event
	local playChip = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 122),
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Text = "",
		RichText = true,
		FontFace = F.heading,
		TextSize = 14,
		TextColor3 = T.text,
		AutoButtonColor = false,
		Visible = false,
		Parent = lobbyRoot,
	}, { Kit.corner(), Kit.pad(0, 14), Kit.stroke(T.mint, 1, 0.4) })
	playChip.Activated:Connect(function()
		hub.open("daily")
	end)

	-- Keep the bar in Roblox's top bar row (right of its buttons), the two
	-- chips under it, and everything big enough to tap on a touch screen.
	Responsive.watch(function()
		local barRow = Responsive.topbar
		local right = 24 + Responsive.topbarRight
		local pillHeight = if Responsive.touch then math.clamp(barRow - 8, 44, 56) else 44
		bar.Size = UDim2.fromOffset(0, pillHeight + 4)
		bar.Position = UDim2.new(1, -right, 0, math.max(6, (barRow - pillHeight - 4) / 2))
		for _, child in bar:GetChildren() do
			if child:IsA("GuiObject") then
				child.Size = UDim2.fromOffset(child.Size.X.Offset, pillHeight)
			end
		end
		local chipHeight = if Responsive.touch then 44 else 34
		local below = math.max(barRow, 58) + 8
		eventChip.Position = UDim2.new(1, -24, 0, below)
		eventChip.Size = UDim2.fromOffset(0, chipHeight)
		playChip.Position = UDim2.new(1, -24, 0, below + chipHeight + 8)
		playChip.Size = UDim2.fromOffset(0, chipHeight)
		toasts.Position = UDim2.new(0.5, 0, 0, below)
	end)

	-- minutes until the next playtime reward, and what it is
	local function nextPlaytime(): (number?, string?)
		local s = snap
		if not s or not s.playtime.nextMinutes then
			return nil, nil
		end
		local left = math.max(1, math.ceil((s.playtime.nextMinutes * 60 - s.playtime.seconds) / 60))
		return left, s.playtime.nextReward
	end

	-- Lobby: extra mode buttons under the two mode cards -------------------------------------
	local column = lobbyRoot:FindFirstChild("Column")
	local dailyButton: TextButton? = nil
	local rankedButton: TextButton? = nil
	if column and column:IsA("Frame") then
		local modes = make("Frame", { Name = "MoreModes", Size = UDim2.new(1, 0, 0, if Responsive.touch then 56 else 48), BackgroundTransparency = 1, LayoutOrder = 6, Parent = column }, {
			Kit.list(Enum.FillDirection.Horizontal, 10),
		})
		local function modeButton(text: string, order: number, onClick: () -> ()): TextButton
			local b = Kit.button(text, "dark")
			b.Size = UDim2.new(1 / 3, -7, 1, 0)
			b.TextSize = 16
			b.LayoutOrder = order
			b.Parent = modes
			b.Activated:Connect(function()
				onClick()
			end)
			return b
		end
		dailyButton = modeButton("📅  DAILY 7", 1, function()
			local s = snap
			if s and s.dailyDone then
				hub.open("daily")
			else
				RequestEvent:FireServer("daily")
			end
		end)
		rankedButton = modeButton("🏅  RANKED", 2, function()
			local s = snap
			if s and (not s.ranked.unlocked or not s.ranked.available) then
				hub.open("ranked")
			else
				RequestEvent:FireServer("ranked")
			end
		end)
		modeButton("🛒  SHOP", 3, function()
			hub.open("shop")
		end)
	end

	local function renderLobby(s: PTypes.Snapshot)
		levelText.Text = `LV <font color="#C8FF2E">{s.level}</font>`
		xpFill.Size = UDim2.fromScale(if s.xpNeeded > 0 then s.xpInto / s.xpNeeded else 1, 1)
		coinsText.Text = `🪙 {Hub.commas(s.coins)}`
		streakText.Text = `🔥 {s.streak}`
		local ev = s.event
		eventChip.Visible = true
		eventChip.Text = `{ev.emoji}  {string.upper(ev.name)}  ·  {math.min(ev.rounds, ev.goal)}/{ev.goal}  ·  XP x{ev.xp}`
		eventChip.TextColor3 = Hub.color(ev.color)
		eventStroke.Color = Hub.color(ev.color)
		if dailyButton then
			dailyButton.Text = if s.dailyDone then "📅  DAILY 7 ✓" else "📅  DAILY 7"
		end
		local left, reward = nextPlaytime()
		playChip.Visible = true
		playChip.Text = if left
			then `🎁  NEXT REWARD IN {left} MIN  ·  <font color="#40F0BE">{reward}</font>`
			else "🎁  ALL PLAYTIME REWARDS DONE TODAY"
		if rankedButton then
			rankedButton.Text = if s.ranked.unlocked and s.ranked.available then `🏅  {string.upper(s.ranked.division)}` else `🔒  RANKED (LV {s.ranked.minLevel})`
		end
	end

	-- Cosmetics -----------------------------------------------------------------------------
	local function equippedItem(kind: string): Catalog.Item?
		local s = snap
		local id = s and s.equipped[kind]
		return if id then Catalog.get(id) else nil
	end

	local function applyCabinetSkin()
		local item = equippedItem("cabinet")
		if item and item.top and item.bottom then
			Cabinet.setSkin(Hub.color(item.top), Hub.color(item.bottom), if item.id == Catalog.DEFAULTS.cabinet then nil else Hub.color(item.led))
		end
	end

	-- Background: a colour grade over the stadium (only on your screen).
	local grade = make("ColorCorrectionEffect", { Name = "FillionBackground", Parent = Lighting })
	local function applyBackground()
		local item = equippedItem("background")
		Kit.tween(grade, 0.8, {
			TintColor = Hub.color(item and item.tint, Color3.new(1, 1, 1)),
			Saturation = item and item.saturation or 0,
			Contrast = item and item.contrast or 0,
			Brightness = item and item.brightness or 0,
		})
	end

	-- Font: swap the font family on every screen, keeping each text's weight.
	local fontFamily: string? = nil
	local function restyle(obj: Instance)
		local family = fontFamily
		if family and (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then
			local f = obj.FontFace
			if f.Family ~= family then
				obj.FontFace = Font.new(family, f.Weight, f.Style)
			end
		end
	end
	local function applyFont()
		local item = equippedItem("font")
		local name = item and item.fontName or "BuilderSans"
		local ok, font = pcall(function()
			return Font.fromEnum((Enum.Font :: any)[name])
		end)
		local family = if ok then font.Family else nil
		if family == fontFamily then
			return
		end
		fontFamily = family
		for _, obj in gui:GetDescendants() do
			restyle(obj)
		end
	end
	gui.DescendantAdded:Connect(restyle)

	-- Weather: things drifting down over the screen.
	local weatherLayer = make("Frame", { Name = "Weather", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = gui })
	task.spawn(function()
		while true do
			local item = equippedItem("weather")
			local count = item and item.count or 0
			if count > 0 and item and item.emoji and item.emoji ~= "" and #weatherLayer:GetChildren() < count then
				local x = math.random()
				local fall = 6 + math.random() * 5
				local flake = Kit.text({
					Text = item.emoji,
					TextSize = math.random(12, 24),
					TextColor3 = Hub.color(item.color, Color3.new(1, 1, 1)),
					TextTransparency = 0.15 + math.random() * 0.3,
					TextXAlignment = Enum.TextXAlignment.Center,
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(x, 0, 0, 0),
					Size = UDim2.fromOffset(30, 30),
					ZIndex = 3,
					Parent = weatherLayer,
				})
				Kit.tween(flake, fall, { Position = UDim2.new(x + (math.random() - 0.5) * 0.15, 0, 1, 40), Rotation = math.random(-120, 120) }, Enum.EasingStyle.Linear)
				task.delay(fall, function()
					flake:Destroy()
				end)
				task.wait(fall / count)
			else
				task.wait(0.5)
			end
		end
	end)

	-- A burst of your answer effect where the clue card is.
	local function lockEffect()
		local item = equippedItem("effect")
		local color = Hub.color(item and item.color, T.lime)
		local emoji = if item and item.emoji and item.emoji ~= "" then item.emoji else "●"
		local count = if emoji == "●" then 10 else 14
		local effectY = Responsive.topbar + 220 -- about where the answer box is
		for i = 1, count do
			local angle = (i / count) * math.pi * 2 + math.random() * 0.4
			local distance = 120 + math.random() * 120
			local bit = Kit.text({
				Text = emoji,
				TextSize = if emoji == "●" then 14 else 26,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, effectY),
				Size = UDim2.fromOffset(36, 36),
				ZIndex = 30,
				Parent = layer,
			})
			Kit.tween(bit, 0.8, { Position = UDim2.new(0.5, math.cos(angle) * distance, 0, effectY + math.sin(angle) * distance * 0.6), TextTransparency = 1, Rotation = math.random(-90, 90) })
			task.delay(0.85, function()
				bit:Destroy()
			end)
		end
	end

	-- Your celebration when you win a round (or set a new solo best).
	local function celebrate()
		local item = equippedItem("celebration")
		local emoji = item and item.emoji or "🎉"
		local text = item and item.text or "WINNER!"
		local banner = Kit.text({
			Text = text,
			FontFace = F.display,
			TextSize = 64,
			TextColor3 = T.gold,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.2),
			Size = UDim2.new(1, 0, 0, 80),
			ZIndex = 30,
			Parent = layer,
		})
		Kit.stroke(T.ink, 3).Parent = banner
		Kit.pop(banner, 0.4)
		task.delay(2.6, function()
			Kit.tween(banner, 0.4, { TextTransparency = 1 })
			task.wait(0.4)
			banner:Destroy()
		end)
		for _ = 1, 36 do
			local x = math.random()
			local drop = Kit.text({
				Text = emoji,
				TextSize = math.random(22, 38),
				TextXAlignment = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(x, 0, 0, -10),
				Size = UDim2.fromOffset(44, 44),
				ZIndex = 29,
				Parent = layer,
			})
			local fall = 2 + math.random() * 1.5
			task.delay(math.random() * 0.8, function()
				Kit.tween(drop, fall, { Position = UDim2.new(x + (math.random() - 0.5) * 0.1, 0, 1, 60), Rotation = math.random(-180, 180) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.wait(fall)
				drop:Destroy()
			end)
		end
	end

	-- In a round: Hint and Skip ---------------------------------------------------------------
	local helperBar = make("Frame", {
		Name = "Helpers",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(190, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = ctx.hudRoot,
	}, { Kit.list(Enum.FillDirection.Vertical, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	local hintButton = Kit.button("💡  HINT", "dark")
	hintButton.Size = UDim2.fromOffset(170, 44)
	hintButton.TextSize = 15
	hintButton.LayoutOrder = 1
	hintButton.Parent = helperBar
	local skipButton = Kit.button("⏭  SKIP", "dark")
	skipButton.Size = UDim2.fromOffset(170, 44)
	skipButton.TextSize = 15
	skipButton.LayoutOrder = 2
	skipButton.Parent = helperBar
	local goldenButton = Kit.button("🌟  GOLDEN", "dark")
	goldenButton.Size = UDim2.fromOffset(170, 44)
	goldenButton.TextSize = 15
	goldenButton.TextColor3 = T.gold
	goldenButton.LayoutOrder = 3
	goldenButton.Parent = helperBar
	-- phones: a narrower column of bigger buttons, so it stays clear of the clue card
	local helperButtons = { hintButton, skipButton, goldenButton }
	local hintCallout = Kit.text({
		Text = "",
		RichText = true,
		TextSize = 15,
		TextColor3 = T.ink,
		BackgroundColor3 = T.lime,
		BackgroundTransparency = 0,
		Size = UDim2.fromOffset(190, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
		Visible = false,
		Parent = helperBar,
	})
	Kit.corner(12).Parent = hintCallout
	Kit.pad(10, 12).Parent = hintCallout
	Responsive.watch(function()
		local width = if Responsive.compact then 140 else 190
		helperBar.Size = UDim2.fromOffset(width, 0)
		helperBar.Position = UDim2.new(1, if Responsive.compact then -10 else -20, 0.5, Responsive.topbar / 2)
		for _, b in helperButtons do
			b.Size = UDim2.fromOffset(width - 20, if Responsive.touch then 56 else 44)
			b.TextSize = if Responsive.compact then 14 else 15
		end
		hintCallout.Size = UDim2.fromOffset(width, 0)
		hintCallout.TextSize = if Responsive.compact then 14 else 15
	end)

	local state: Types.State = { phase = "lobby", round = 0, question = 0, questionsPerRound = Config.QUESTIONS_PER_ROUND, rows = {} }

	local function allowed(helper: string, mode: string?): boolean
		local rule = Settings.HELPERS[helper]
		return rule ~= nil and mode ~= nil and rule.modes[mode] == true
	end

	local function renderHelpers()
		local s = state
		local inQuestion = s.phase == "question" and s.myAnswer == nil
		local hintOk = allowed("hint", s.mode)
		local skipOk = allowed("skip", s.mode)
		local goldenOk = allowed("rarest", s.mode)
		helperBar.Visible = s.phase == "question" and (hintOk or skipOk or goldenOk)
		hintButton.Visible = hintOk
		skipButton.Visible = skipOk
		goldenButton.Visible = goldenOk
		local tokens = if snap then snap.tokens else { hint = 0, skip = 0, rarest = 0 }
		goldenButton.Text = if s.rarestUsed then "🌟  GOLDEN USED" else `🌟  GOLDEN  ({tokens.rarest})`
		goldenButton.TextTransparency = if inQuestion and not s.rarestUsed then 0 else 0.5
		hintButton.Text = if s.hintUsed then "💡  HINT USED" else `💡  HINT  ({tokens.hint})`
		skipButton.Text = if s.skipUsed then "⏭  SKIP USED" else `⏭  SKIP  ({tokens.skip})`
		hintButton.TextTransparency = if inQuestion and not s.hintUsed then 0 else 0.5
		skipButton.TextTransparency = if inQuestion and not s.skipUsed then 0 else 0.5
	end

	local busy = false
	local function useHelper(helper: string)
		if busy or state.phase ~= "question" or state.myAnswer then
			return
		end
		busy = true
		task.spawn(function()
			local reply = call("helper", helper)
			busy = false
			if reply.ok and helper == "hint" and reply.message then
				hintCallout.Text = `<b>HINT</b>\n{reply.message}`
				hintCallout.Visible = true
				Kit.pop(hintCallout, 0.9)
				Kit.sound("good")
			elseif reply.message then
				toast(reply.message, if reply.ok then T.good else T.warn)
			end
		end)
	end
	hintButton.Activated:Connect(function()
		useHelper("hint")
	end)
	skipButton.Activated:Connect(function()
		useHelper("skip")
	end)
	goldenButton.Activated:Connect(function()
		useHelper("rarest")
	end)

	-- Server -> screen ------------------------------------------------------------------------
	StateEvent.OnClientEvent:Connect(function(newState: Types.State)
		local prev = state
		state = newState
		if newState.phase ~= "question" or prev.prompt ~= newState.prompt then
			hintCallout.Visible = false
		end
		if newState.phase ~= "lobby" and hub.isOpen() then
			hub.close()
		end
		renderHelpers()
		if newState.phase == "roundEnd" and prev.phase ~= "roundEnd" then
			local won = false
			for _, r in newState.rows do
				if r.userId == player.UserId and r.isWinner and newState.mode ~= "solo" and newState.mode ~= "daily" then
					won = true
				end
			end
			if won or (newState.mode == "solo" and newState.newBest) then
				task.delay(0.6, celebrate)
			end
		end
	end)

	ResultEvent.OnClientEvent:Connect(function(result: Types.AnswerResult)
		if result.verdict == "locked" then
			lockEffect()
		end
	end)

	SnapshotEvent.OnClientEvent:Connect(function(s: PTypes.Snapshot)
		snap = s
		renderLobby(s)
		renderHelpers()
		applyCabinetSkin()
		applyBackground()
		applyFont()
		hub.update(s)
	end)

	local NOTICE_COLOR: { [string]: Color3 } = {
		levelUp = T.lime,
		reward = T.gold,
		streak = T.warn,
		event = T.gold,
		unlock = T.mint,
		info = T.text,
		error = T.warn,
		rating = T.violet,
		purchase = T.gold,
	}
	NoticeEvent.OnClientEvent:Connect(function(n: PTypes.Notice)
		local color = if n.color then Hub.color(n.color) else NOTICE_COLOR[n.kind] or T.text
		toast(n.title, color, n.body)
		if n.kind == "purchase" then
			Kit.purchase()
		elseif n.kind == "levelUp" then
			Kit.sound("win")
		elseif n.kind == "error" then
			Kit.sound("bad")
		elseif n.kind ~= "info" then
			Kit.sound("good")
		end
	end)

	-- Leaving reminder ----------------------------------------------------------------------------
	-- A game can't stop someone closing Roblox. Opening the Roblox menu is
	-- the usual way out, so that's when we remind them how close a reward is:
	-- a Roblox notification (shown above the menu) and a banner in the game.
	local reminder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(440, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 45,
		Parent = layer,
	}, { Kit.corner(22), Kit.stroke(T.mint, 2, 0.2), Kit.pad(20), Kit.list(Enum.FillDirection.Vertical, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	local reminderTitle = Kit.text({ Text = "", FontFace = F.display, TextSize = 28, TextColor3 = T.mint, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 46, Parent = reminder })
	local reminderBody = Kit.text({ Text = "", RichText = true, TextSize = 17, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 46, Parent = reminder })
	local reminderTrack = make("Frame", { Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = T.edge, BorderSizePixel = 0, LayoutOrder = 3, ZIndex = 46, Parent = reminder }, { Kit.corner() })
	local reminderFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.mint, BorderSizePixel = 0, ZIndex = 47, Parent = reminderTrack }, { Kit.corner() })
	local keepPlaying = Kit.button("KEEP PLAYING", "primary")
	keepPlaying.Size = UDim2.fromOffset(220, if Responsive.touch then 56 else 46)
	keepPlaying.LayoutOrder = 4
	keepPlaying.ZIndex = 46
	keepPlaying.Parent = reminder
	keepPlaying.Activated:Connect(function()
		reminder.Visible = false
	end)

	GuiService.MenuOpened:Connect(function()
		local left, reward = nextPlaytime()
		local s = snap
		if not left or not reward or not s then
			return
		end
		pcall(function()
			StarterGui:SetCore("SendNotification", {
				Title = "Don't go yet! 🎁",
				Text = `{left} more min of play unlocks {reward}`,
				Duration = 8,
			})
		end)
		reminderTitle.Text = "So close! 🎁"
		reminderBody.Text = `Just <b>{left} more minute{if left == 1 then "" else "s"}</b> of play to unlock <font color="#40F0BE"><b>{reward}</b></font>.\nYour minutes are saved, so you can always pick up later.`
		-- progress from the last reward to the next one
		local milestones = Playtime.MILESTONES
		local from = if s.playtime.reached > 0 then milestones[s.playtime.reached].minutes * 60 else 0
		local to = (s.playtime.nextMinutes :: number) * 60
		reminderFill.Size = UDim2.fromScale(math.clamp((s.playtime.seconds - from) / math.max(1, to - from), 0.05, 1), 1)
		reminder.Visible = true
		Kit.pop(reminder, 0.85)
	end)

	-- Ask for our snapshot until it arrives (the save may still be loading).
	task.spawn(function()
		for _ = 1, 15 do
			if snap then
				return
			end
			call("snapshot")
			task.wait(2)
		end
	end)

	-- other screens (Social) share the toasts and the Hub
	return {
		toast = toast,
		openHub = function(tab: string?)
			hub.open(tab)
		end,
	}
end

return Controller
