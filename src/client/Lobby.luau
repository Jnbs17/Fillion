--!strict
--[[
	Lobby screen: title, the two ways to play, your session stats, and the
	top trophy on show.
]]

local TweenService = game:GetService("TweenService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Kit = require(script.Parent.Kit)
local Responsive = require(script.Parent.Responsive)
local Trophy = require(script.Parent.Trophy)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Lobby = {}

export type Lobby = {
	root: CanvasGroup,
	solo: TextButton,
	online: TextButton,
	onlineCount: TextLabel,
	stats: TextLabel,
}

type CardParts = { icon: Frame, title: TextLabel, body: TextLabel, arrow: Frame }

local function modeCard(order: number, primary: boolean, icon: string, tag: string, title: string, body: string): (TextButton, TextLabel, CardParts)
	local card = Kit.button("", "dark")
	card.Size = UDim2.new(0.5, -8, 1, 0)
	card.LayoutOrder = order
	card.BackgroundTransparency = 0.2
	-- cards are rounded rectangles, not pills
	local c = card:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, 24)
	end
	Kit.sheen().Parent = card
	if primary then
		local glow = Kit.stroke(T.lime, 2, 0.15)
		Kit.gradient({ T.lime, T.mint, T.violet }, 45).Parent = glow
		glow.Parent = card
	end
	Kit.pad(20, 20).Parent = card

	local iconBubble = make("Frame", {
		Size = UDim2.fromOffset(48, 48),
		BackgroundColor3 = if primary then Color3.new(1, 1, 1) else T.panel2,
		BorderSizePixel = 0,
		Parent = card,
	}, { Kit.corner(16) })
	if primary then
		Kit.gradient({ T.lime, T.mint }, 45).Parent = iconBubble
	end
	Kit.text({ Text = icon, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = iconBubble })

	local tagRow = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(120, 24), BackgroundTransparency = 1, Parent = card }, {
		Kit.list(Enum.FillDirection.Horizontal, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	if primary then
		local dot = make("Frame", { Size = UDim2.fromOffset(8, 8), BackgroundColor3 = T.good, BorderSizePixel = 0, LayoutOrder = 1, Parent = tagRow }, { Kit.corner() })
		TweenService:Create(dot, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { BackgroundTransparency = 0.7 }):Play()
	end
	Kit.text({
		Text = tag,
		FontFace = F.heading,
		TextSize = 13,
		TextColor3 = T.muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Right,
		LayoutOrder = 2,
		Parent = tagRow,
	})

	local titleLabel = Kit.text({ Text = title, FontFace = F.display, TextSize = 28, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 32), Parent = card })
	local bodyLabel = Kit.text({
		Text = body,
		TextSize = 16,
		TextColor3 = T.muted,
		Position = UDim2.fromOffset(0, 100),
		Size = UDim2.new(1, -40, 1, -100),
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local arrow = make("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = if primary then T.lime else T.panel2,
		BorderSizePixel = 0,
		Parent = card,
	}, { Kit.corner() })
	Kit.text({ Text = "→", FontFace = F.display, TextSize = 20, TextColor3 = if primary then T.ink else T.text, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = arrow })
	return card, bodyLabel, { icon = iconBubble, title = titleLabel, body = bodyLabel, arrow = arrow }
end

-- Phones get a tighter card: smaller icon, title and text.
local function layoutCard(card: TextButton, parts: CardParts, compact: boolean)
	local pad = card:FindFirstChildOfClass("UIPadding")
	if pad then
		local p = UDim.new(0, if compact then 16 else 20)
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	end
	local iconSize = if compact then 40 else 48
	parts.icon.Size = UDim2.fromOffset(iconSize, iconSize)
	parts.title.TextSize = if compact then 24 else 28
	parts.title.Position = UDim2.fromOffset(0, iconSize + (if compact then 10 else 16))
	local bodyY = iconSize + (if compact then 40 else 52)
	parts.body.TextSize = if compact then 15 else 16
	parts.body.Position = UDim2.fromOffset(0, bodyY)
	parts.body.Size = UDim2.new(1, -44, 1, -bodyY)
end

function Lobby.build(parent: Instance): Lobby
	local root = make("CanvasGroup", {
		Name = "Lobby",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	-- dark wash, strongest on the left behind the text
	Responsive.fit(root)
	local wash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BorderSizePixel = 0, Parent = root }, {
		make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new(0.55, 0.5),
				NumberSequenceKeypoint.new(1, 0.85),
			}),
		}),
	})
	Responsive.bleed(wash)

	local column = make("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.06, 0, 0.5, 0),
		Size = UDim2.new(0.88, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		make("UISizeConstraint", { MaxSize = Vector2.new(620, math.huge) }),
		Kit.list(Enum.FillDirection.Vertical, 16),
	})
	local columnList = column:FindFirstChildOfClass("UIListLayout") :: UIListLayout

	local chip = Kit.chip("⚽  THE FOOTBALL NAMING GAME", T.lime)
	chip.LayoutOrder = 1
	chip.Parent = column

	local title = Kit.text({
		Text = "FILLION",
		FontFace = F.display,
		TextScaled = true,
		Size = UDim2.new(1, 0, 0, 124),
		LayoutOrder = 2,
		Parent = column,
	})
	make("UITextSizeConstraint", { MaxTextSize = 132, Parent = title })
	local titleGradient = Kit.gradient({ T.text, T.lime, T.mint, T.text }, 0)
	titleGradient.Parent = title
	Kit.shimmer(titleGradient, 4)

	local tagline = Kit.text({
		Text = "Seven clues. One answer each. The more niche your pick, the bigger the trophy.",
		TextSize = 21,
		TextColor3 = T.muted,
		Size = UDim2.new(1, 0, 0, 54),
		LayoutOrder = 3,
		Parent = column,
	})

	local cards = make("Frame", { Size = UDim2.new(1, 0, 0, 196), BackgroundTransparency = 1, LayoutOrder = 4, Parent = column }, {
		Kit.list(Enum.FillDirection.Horizontal, 16),
	})
	local cardsList = cards:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local online, onlineCount, onlineParts = modeCard(1, true, "🌍", "LIVE", "Play online", "Same clues for everyone. Top the table to win the round.")
	online.Parent = cards
	local solo, _, soloParts = modeCard(2, false, "🎯", "SOLO", "Practice", "Just you against the clock. Chase your best score.")
	solo.Parent = cards

	-- stats pill
	local statsPill = make("Frame", {
		Size = UDim2.new(0, 0, 0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		LayoutOrder = 5,
		Parent = column,
	}, { Kit.corner(), Kit.stroke(T.line, 1, 0.88), Kit.pad(0, 18) })
	local stats = Kit.text({
		Text = "",
		RichText = true,
		FontFace = F.bodyBold,
		TextSize = 16,
		TextColor3 = T.muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 44),
		TextWrapped = false,
		Parent = statsPill,
	})

	-- The top trophy, on show at the right on wide screens.
	local showcase = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.78, 0.5),
		Size = UDim2.fromOffset(340, 340),
		BackgroundTransparency = 1,
		Parent = root,
	})
	local top = Trophy.TOP_TIER
	local cup = Trophy.build(top, 340)
	cup.Parent = showcase
	TweenService:Create(cup, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromOffset(0, -14) }):Play()
	Kit.text({
		Text = `RAREST ANSWER  ·  {string.upper(Config.TIERS[#Config.TIERS].name)}  ·  {Config.TIERS[#Config.TIERS].points} PTS`,
		FontFace = F.heading,
		TextSize = 14,
		TextColor3 = T.gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 14),
		Size = UDim2.new(1.4, 0, 0, 20),
		Parent = showcase,
	})
	-- Phones: the column sits below Roblox's top bar, leaving the right side for
	-- the level / coins bar and event chips (Progression/Controller.luau).
	Responsive.watch(function()
		local compact = Responsive.compact
		local top = Responsive.topbar
		showcase.Visible = not compact and Responsive.width >= 1100
		chip.Visible = not compact
		columnList.Padding = UDim.new(0, if compact then 10 else 16)
		if compact then
			local width = math.clamp(Responsive.width - 32 - 410, 420, 620)
			column.Position = UDim2.new(0, 32, 0.5, top / 2)
			column.Size = UDim2.new(0, width, 0, 0)
		else
			column.Position = UDim2.new(0.06, 0, 0.5, if Responsive.height < 760 then top / 2 else 0)
			column.Size = UDim2.new(0.88, 0, 0, 0)
		end
		title.Size = UDim2.new(1, 0, 0, if compact then 72 else 124)
		tagline.TextSize = if compact then 17 else 21
		tagline.Size = UDim2.new(1, 0, 0, if compact then 44 else 54)
		cards.Size = UDim2.new(1, 0, 0, if compact then 156 else 196)
		cardsList.Padding = UDim.new(0, if compact then 12 else 16)
		online.Size = UDim2.new(0.5, if compact then -6 else -8, 1, 0)
		solo.Size = online.Size
		layoutCard(online, onlineParts, compact)
		layoutCard(solo, soloParts, compact)
		-- phones: the session stats make room for the PARTY / DUEL row (Social/Controller.luau)
		statsPill.Visible = not compact
		statsPill.Size = UDim2.new(0, 0, 0, if compact then 38 else 44)
		stats.Size = UDim2.fromOffset(0, if compact then 38 else 44)
		stats.TextSize = if compact then 15 else 16
	end)

	return { root = root, solo = solo, online = online, onlineCount = onlineCount, stats = stats }
end

return Lobby
