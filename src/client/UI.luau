--!strict
--[[
	UI: builds every screen of Fillion in code, so there is nothing to draw by
	hand in Studio. Main.client.luau decides what to show; this file only
	creates the pieces and hands them back.

	Look: night-match scoreboard. Deep navy panels, floodlight-lime accents.
]]

local UI = {}

UI.Colors = {
	panel = Color3.fromRGB(12, 22, 38),
	panelLight = Color3.fromRGB(24, 38, 60),
	lime = Color3.fromRGB(212, 255, 58),
	text = Color3.fromRGB(245, 248, 252),
	muted = Color3.fromRGB(150, 170, 195),
	good = Color3.fromRGB(110, 231, 140),
	bad = Color3.fromRGB(255, 99, 99),
	warn = Color3.fromRGB(255, 190, 70),
	ink = Color3.fromRGB(10, 16, 26),
}

local HEADING = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local BODY_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
UI.Fonts = { heading = HEADING, body = BODY, bodyBold = BODY_BOLD }

-- make("Frame", { Size = ... }, { child1, child2 })
local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
UI.make = make

local function corner(px: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, px) })
end

local function pad(px: number): UIPadding
	return make("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
	})
end

local function text(props: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		TextColor3 = UI.Colors.text,
		FontFace = BODY,
		TextScaled = true,
		TextWrapped = true,
	}
	for k, v in props do
		if k ~= "MaxTextSize" then -- not a real property; used for the size limit below
			defaults[k] = v
		end
	end
	local label = make("TextLabel", defaults)
	make("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 28, MinTextSize = 10, Parent = label })
	return label
end

local function button(label: string, primary: boolean): TextButton
	local b = make("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = if primary then UI.Colors.lime else UI.Colors.panelLight,
		TextColor3 = if primary then UI.Colors.ink else UI.Colors.text,
		FontFace = HEADING,
		Text = label,
		TextScaled = true,
	}, {
		corner(12),
		make("UITextSizeConstraint", { MaxTextSize = 24 }),
		pad(10),
	})
	return b
end

local function panel(props: { [string]: any }): Frame
	local defaults: { [string]: any } = {
		BackgroundColor3 = UI.Colors.panel,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
	}
	for k, v in props do
		defaults[k] = v
	end
	return make("Frame", defaults, { corner(16) })
end

export type Refs = {
	gui: ScreenGui,
	lobby: Frame,
	soloButton: TextButton,
	onlineButton: TextButton,
	hud: Frame,
	leaveButton: TextButton,
	statusPill: TextLabel,
	timerText: TextLabel,
	timerFill: Frame,
	questionCard: Frame,
	prompt: TextLabel,
	subPrompt: TextLabel,
	input: TextBox,
	goButton: TextButton,
	feedback: TextLabel,
	mine: TextLabel,
	feedList: Frame,
	tableList: Frame,
	overlay: Frame,
	overlayTitle: TextLabel,
	overlayBody: TextLabel,
	overlayButton: TextButton,
}

function UI.build(parent: Instance): Refs
	local gui = make("ScreenGui", {
		Name = "FillionUI",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	-- LOBBY -------------------------------------------------------------------
	local lobby = panel({
		Name = "Lobby",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.8),
		Parent = gui,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(560, 520), Parent = lobby })
	pad(24).Parent = lobby
	make("UIListLayout", {
		Padding = UDim.new(0, 12),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = lobby,
	})
	text({ Text = "FILLION", FontFace = HEADING, TextColor3 = UI.Colors.lime, Size = UDim2.new(1, 0, 0.2, 0), MaxTextSize = 72, LayoutOrder = 1, Parent = lobby })
	text({ Text = "The football naming game", TextColor3 = UI.Colors.muted, Size = UDim2.new(1, 0, 0.08, 0), LayoutOrder = 2, Parent = lobby })
	text({
		Text = "Each round has 7 clues. Type as many players as you can that fit the clue before the clock runs out. Top of the table after 7 clues wins the round.",
		Size = UDim2.new(1, 0, 0.24, 0),
		MaxTextSize = 20,
		LayoutOrder = 3,
		Parent = lobby,
	})
	local soloButton = button("PLAY SOLO", false)
	soloButton.Size = UDim2.new(1, 0, 0.14, 0)
	soloButton.LayoutOrder = 4
	soloButton.Parent = lobby
	local onlineButton = button("PLAY ONLINE", true)
	onlineButton.Size = UDim2.new(1, 0, 0.14, 0)
	onlineButton.LayoutOrder = 5
	onlineButton.Parent = lobby

	-- HUD ---------------------------------------------------------------------
	local hud = make("Frame", { Name = "HUD", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	pad(16).Parent = hud

	-- top bar: leave | round pill | timer
	local leaveButton = button("LEAVE", false)
	leaveButton.Size = UDim2.fromOffset(110, 44)
	leaveButton.Position = UDim2.fromOffset(0, 40)
	leaveButton.Parent = hud

	local statusPill = text({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.new(0.5, 0, 0, 44),
		BackgroundTransparency = 0.08,
		BackgroundColor3 = UI.Colors.panel,
		FontFace = HEADING,
		TextColor3 = UI.Colors.lime,
		MaxTextSize = 22,
		Parent = hud,
	})
	corner(22).Parent = statusPill
	pad(8).Parent = statusPill

	local timerText = text({
		Name = "Timer",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 40),
		Size = UDim2.fromOffset(80, 44),
		BackgroundTransparency = 0.08,
		BackgroundColor3 = UI.Colors.panel,
		FontFace = HEADING,
		MaxTextSize = 26,
		Parent = hud,
	})
	corner(22).Parent = timerText

	-- question card
	local questionCard = panel({
		Name = "Question",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.new(0.5, 0, 0.42, 0),
		Parent = hud,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(320, 260), Parent = questionCard })
	pad(18).Parent = questionCard

	local timerTrack = make("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = UI.Colors.panelLight,
		BorderSizePixel = 0,
		Parent = questionCard,
	}, { corner(3) })
	local timerFill = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UI.Colors.lime,
		BorderSizePixel = 0,
		Parent = timerTrack,
	}, { corner(3) })

	local prompt = text({
		Name = "Prompt",
		Position = UDim2.fromOffset(0, 16),
		Size = UDim2.new(1, 0, 0.36, 0),
		FontFace = HEADING,
		MaxTextSize = 34,
		Parent = questionCard,
	})
	local subPrompt = text({
		Name = "Sub",
		Position = UDim2.new(0, 0, 0.36, 22),
		Size = UDim2.new(1, 0, 0, 22),
		TextColor3 = UI.Colors.muted,
		MaxTextSize = 18,
		Parent = questionCard,
	})

	local inputRow = make("Frame", {
		Position = UDim2.new(0, 0, 0.36, 54),
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundTransparency = 1,
		Parent = questionCard,
	})
	local input = make("TextBox", {
		Name = "Answer",
		Size = UDim2.new(1, -96, 1, 0),
		BackgroundColor3 = UI.Colors.text,
		TextColor3 = UI.Colors.ink,
		PlaceholderText = "Type a player, press Enter",
		PlaceholderColor3 = Color3.fromRGB(120, 130, 145),
		FontFace = BODY_BOLD,
		TextSize = 24,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = inputRow,
	}, { corner(12), pad(12) })
	local goButton = button("GO", true)
	goButton.AnchorPoint = Vector2.new(1, 0)
	goButton.Position = UDim2.fromScale(1, 0)
	goButton.Size = UDim2.new(0, 84, 1, 0)
	goButton.Parent = inputRow

	local feedback = text({
		Name = "Feedback",
		Position = UDim2.new(0, 0, 0.36, 114),
		Size = UDim2.new(1, 0, 0, 24),
		FontFace = BODY_BOLD,
		MaxTextSize = 20,
		Text = "",
		Parent = questionCard,
	})
	local mine = text({
		Name = "Mine",
		Position = UDim2.new(0, 0, 0.36, 144),
		Size = UDim2.new(1, 0, 0.64, -144),
		TextColor3 = UI.Colors.good,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 18,
		Text = "",
		Parent = questionCard,
	})

	-- live feed (bottom left)
	local feedPanel = panel({
		Name = "Feed",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.24, 0, 0.36, 0),
		Parent = hud,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(200, 160), Parent = feedPanel })
	pad(12).Parent = feedPanel
	text({ Text = "LIVE", FontFace = HEADING, TextColor3 = UI.Colors.lime, Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, Parent = feedPanel })
	local feedList = make("Frame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, Parent = feedPanel })
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom, Parent = feedList })

	-- table (right)
	local tablePanel = panel({
		Name = "Table",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 100),
		Size = UDim2.new(0.22, 0, 0.6, 0),
		Parent = hud,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(200, 200), Parent = tablePanel })
	pad(12).Parent = tablePanel
	text({ Text = "TABLE", FontFace = HEADING, TextColor3 = UI.Colors.lime, Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, Parent = tablePanel })
	local tableList = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 1, -26),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = tablePanel,
	})
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tableList })

	-- overlay card (waiting, countdown, round end)
	local overlay = panel({
		Name = "Overlay",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.new(0.5, 0, 0.42, 0),
		Visible = false,
		Parent = hud,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(320, 260), Parent = overlay })
	pad(20).Parent = overlay
	local overlayTitle = text({ FontFace = HEADING, TextColor3 = UI.Colors.lime, Size = UDim2.new(1, 0, 0.3, 0), MaxTextSize = 40, Parent = overlay })
	local overlayBody = text({ Position = UDim2.fromScale(0, 0.32), Size = UDim2.new(1, 0, 0.42, 0), MaxTextSize = 22, Parent = overlay })
	local overlayButton = button("PLAY SOLO INSTEAD", false)
	overlayButton.AnchorPoint = Vector2.new(0.5, 1)
	overlayButton.Position = UDim2.fromScale(0.5, 1)
	overlayButton.Size = UDim2.new(0.8, 0, 0.18, 0)
	overlayButton.Parent = overlay

	gui.Parent = parent

	return {
		gui = gui,
		lobby = lobby,
		soloButton = soloButton,
		onlineButton = onlineButton,
		hud = hud,
		leaveButton = leaveButton,
		statusPill = statusPill,
		timerText = timerText,
		timerFill = timerFill,
		questionCard = questionCard,
		prompt = prompt,
		subPrompt = subPrompt,
		input = input,
		goButton = goButton,
		feedback = feedback,
		mine = mine,
		feedList = feedList,
		tableList = tableList,
		overlay = overlay,
		overlayTitle = overlayTitle,
		overlayBody = overlayBody,
		overlayButton = overlayButton,
	}
end

-- One row of the table: position, name, round score, wins.
function UI.tableRow(rank: number, name: string, score: number, wins: number, isMe: boolean, isWinner: boolean): Frame
	local row = make("Frame", {
		Size = UDim2.new(1, -6, 0, 30),
		BackgroundColor3 = if isWinner then UI.Colors.lime else (if isMe then UI.Colors.panelLight else UI.Colors.panel),
		BackgroundTransparency = if isWinner or isMe then 0 else 1,
		LayoutOrder = rank,
	}, { corner(8) })
	local color = if isWinner then UI.Colors.ink else UI.Colors.text
	text({ Text = tostring(rank), FontFace = HEADING, TextColor3 = color, Size = UDim2.new(0, 24, 1, 0), MaxTextSize = 16, Parent = row })
	text({
		Text = name,
		FontFace = if isMe then BODY_BOLD else BODY,
		TextColor3 = color,
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -110, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextScaled = false,
		TextSize = 16,
		Parent = row,
	})
	text({ Text = tostring(score), FontFace = HEADING, TextColor3 = color, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -40, 0, 0), Size = UDim2.new(0, 36, 1, 0), MaxTextSize = 18, Parent = row })
	text({ Text = "🏆" .. wins, TextColor3 = color, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 40, 1, 0), MaxTextSize = 14, Parent = row })
	return row
end

local function escape(s: string): string
	return (string.gsub(s, "[<>&\"']", {
		["<"] = "&lt;",
		[">"] = "&gt;",
		["&"] = "&amp;",
		['"'] = "&quot;",
		["'"] = "&apos;",
	}))
end

function UI.feedRow(order: number, who: string, name: string, isMe: boolean): TextLabel
	return text({
		Text = `<b>{escape(who)}</b>  {escape(name)}`,
		RichText = true,
		TextColor3 = if isMe then UI.Colors.good else UI.Colors.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = false,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = order,
	})
end

return UI
