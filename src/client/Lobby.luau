--!strict
--[[
	Lobby screen: title, the two ways to play, and your session stats.
]]

local Kit = require(script.Parent.Kit)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Lobby = {}

export type Lobby = {
	root: CanvasGroup,
	solo: TextButton,
	online: TextButton,
	onlineCount: TextLabel,
	stats: TextLabel,
}

local function modeCard(order: number, primary: boolean, tag: string, title: string, body: string): (TextButton, TextLabel)
	local fg = if primary then T.ink else T.text
	local sub = if primary then Color3.fromRGB(40, 52, 20) else T.muted
	local card = Kit.button("", if primary then "primary" else "dark")
	card.Size = UDim2.new(0.5, -8, 1, 0)
	card.LayoutOrder = order
	Kit.pad(18, 20).Parent = card
	Kit.text({ Text = tag, FontFace = F.heading, TextSize = 13, TextColor3 = sub, Size = UDim2.new(1, 0, 0, 16), Parent = card })
	Kit.text({ Text = title, FontFace = F.display, TextSize = 30, TextColor3 = fg, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -30, 0, 36), Parent = card })
	local bodyLabel = Kit.text({ Text = body, TextSize = 16, TextColor3 = sub, Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 1, -64), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })
	Kit.text({ Text = "→", FontFace = F.display, TextSize = 30, TextColor3 = fg, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 18), Size = UDim2.fromOffset(30, 36), TextXAlignment = Enum.TextXAlignment.Right, Parent = card })
	return card, bodyLabel
end

function Lobby.build(parent: Instance): Lobby
	local root = make("CanvasGroup", {
		Name = "Lobby",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	-- dark wash on the left so the text reads over the stadium
	make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.bg,
		BorderSizePixel = 0,
		Parent = root,
	}, {
		make("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.05),
				NumberSequenceKeypoint.new(0.55, 0.45),
				NumberSequenceKeypoint.new(1, 0.95),
			}),
		}),
	})

	local column = make("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0.07, 0, 0.5, 0),
		Size = UDim2.new(0.86, 0, 0, 520),
		BackgroundTransparency = 1,
		Parent = root,
	}, {
		make("UISizeConstraint", { MaxSize = Vector2.new(640, math.huge) }),
		Kit.list(Enum.FillDirection.Vertical, 14),
	})

	local chip = Kit.chip("⚽  THE FOOTBALL NAMING GAME", T.lime)
	chip.LayoutOrder = 1
	chip.Parent = column

	local title = Kit.text({
		Text = "FILLION",
		FontFace = F.display,
		TextSize = 110,
		TextScaled = true,
		Size = UDim2.new(1, 0, 0, 110),
		LayoutOrder = 2,
		Parent = column,
	})
	make("UITextSizeConstraint", { MaxTextSize = 120, Parent = title })
	Kit.gradient({ T.lime, T.mint }, 0).Parent = title

	Kit.text({
		Text = "Seven clues a round. One answer each. Name the right player before the clock runs out, and top the table to take the point.",
		TextSize = 20,
		TextColor3 = T.muted,
		Size = UDim2.new(1, 0, 0, 56),
		LayoutOrder = 3,
		Parent = column,
	})

	local cards = make("Frame", {
		Size = UDim2.new(1, 0, 0, 170),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = column,
	}, { Kit.list(Enum.FillDirection.Horizontal, 16) })
	local online, onlineCount = modeCard(1, true, "ONLINE", "Play the server", "Everyone gets the same clues. Fastest right answers win.")
	online.Parent = cards
	local solo = modeCard(2, false, "SOLO", "Practice", "Just you against the clock. Beat your best score.")
	solo.Parent = cards

	local stats = Kit.text({
		Text = "",
		RichText = true,
		TextSize = 17,
		TextColor3 = T.muted,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 5,
		Parent = column,
	})

	-- How it works
	local how = make("Frame", { Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, LayoutOrder = 6, Parent = column }, {
		Kit.list(Enum.FillDirection.Horizontal, 12),
	})
	for i, step in { "Read the clue", "Type one player", "Lock it in" } do
		local box = make("Frame", { Size = UDim2.new(1 / 3, -8, 1, 0), BackgroundColor3 = T.panel, BackgroundTransparency = 0.25, LayoutOrder = i, Parent = how }, {
			Kit.corner(14),
			Kit.stroke(T.line, 1, 0.5),
			Kit.pad(10, 14),
		})
		Kit.text({ Text = tostring(i), FontFace = F.display, TextSize = 26, TextColor3 = T.lime, Size = UDim2.new(0, 26, 1, 0), Parent = box })
		Kit.text({ Text = step, FontFace = F.bodyBold, TextSize = 16, Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -32, 1, 0), Parent = box })
	end

	return { root = root, solo = solo, online = online, onlineCount = onlineCount, stats = stats }
end

return Lobby
