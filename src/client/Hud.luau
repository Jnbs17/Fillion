--!strict
--[[
	Hud: the in-game screen.

	  top bar        leave button, round + question dots, timer
	  clue card      category, clue, timer bar, then one of:
	                   answer box  -> locked-in card -> everyone's answers
	  player strip   avatars along the bottom, sorted by points, with a
	                 green ring once someone has answered
	  overlays       waiting for players, countdown, full-time podium
]]

local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local Kit = require(script.Parent.Kit)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Hud = {}

export type Hud = {
	root: CanvasGroup,
	leave: TextButton,
	input: TextBox,
	lockButton: TextButton,
	soloInstead: TextButton,
	render: (state: Types.State, myUserId: number, previous: Types.State) -> (),
	onResult: (result: Types.AnswerResult) -> (),
	tick: () -> (),
}

local function timerColor(fraction: number): Color3
	if fraction > 0.5 then
		return T.lime
	elseif fraction > 0.2 then
		return T.warn
	end
	return T.bad
end

function Hud.build(parent: Instance): Hud
	local root = make("CanvasGroup", {
		Name = "Game",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	-- darken top and bottom so the UI reads over the stadium
	make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BorderSizePixel = 0, Parent = root }, {
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.2),
				NumberSequenceKeypoint.new(0.3, 0.55),
				NumberSequenceKeypoint.new(0.7, 0.55),
				NumberSequenceKeypoint.new(1, 0.1),
			}),
		}),
	})

	-- TOP BAR -----------------------------------------------------------------
	local top = make("Frame", {
		Name = "TopBar",
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.pad(0, 24) })

	local leave = Kit.button("✕  LEAVE", "ghost")
	leave.Size = UDim2.fromOffset(120, 44)
	leave.Position = UDim2.fromOffset(0, 6)
	leave.TextSize = 15
	leave.Parent = top

	local centre = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(320, 56),
		BackgroundTransparency = 1,
		Parent = top,
	})
	local roundLabel = Kit.text({
		Text = "",
		FontFace = F.heading,
		TextSize = 15,
		TextColor3 = T.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = centre,
	})
	local pips = make("Frame", {
		Position = UDim2.fromOffset(0, 28),
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Parent = centre,
	}, {
		Kit.list(Enum.FillDirection.Horizontal, 8, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	local pipFrames: { Frame } = {}
	for i = 1, Config.QUESTIONS_PER_ROUND do
		pipFrames[i] = make("Frame", { Size = UDim2.fromOffset(26, 6), BackgroundColor3 = T.line, BorderSizePixel = 0, LayoutOrder = i, Parent = pips }, { Kit.corner() })
	end

	local timerBadge = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(72, 56),
		BackgroundColor3 = T.panel,
		BorderSizePixel = 0,
		Parent = top,
	}, { Kit.corner(16) })
	local timerStroke = Kit.stroke(T.lime, 2)
	timerStroke.Parent = timerBadge
	local timerText = Kit.text({
		Text = "",
		FontFace = F.display,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = timerBadge,
	})

	-- CLUE CARD ---------------------------------------------------------------
	local card = Kit.panel({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 132),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = root,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(760, math.huge), Parent = card })
	Kit.pad(24, 28).Parent = card
	Kit.list(Enum.FillDirection.Vertical, 14).Parent = card

	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = 1, Parent = card })
	local categoryHolder = make("Frame", { Size = UDim2.new(0.6, 0, 1, 0), BackgroundTransparency = 1, Parent = header })
	local questionCount = Kit.text({
		Text = "",
		FontFace = F.heading,
		TextSize = 14,
		TextColor3 = T.muted,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.4, 0, 1, 0),
		Parent = header,
	})

	local prompt = Kit.text({
		Name = "Prompt",
		Text = "",
		FontFace = F.display,
		TextSize = 34,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = card,
	})
	local meta = Kit.text({ Text = "", TextSize = 16, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 3, Parent = card })

	local barTrack = make("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = T.panel2, BorderSizePixel = 0, LayoutOrder = 4, Parent = card }, { Kit.corner() })
	local barFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.lime, BorderSizePixel = 0, Parent = barTrack }, { Kit.corner() })

	-- zone 1: answer box
	local inputZone = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 5, Parent = card }, {
		Kit.list(Enum.FillDirection.Vertical, 8),
	})
	local inputRow = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, LayoutOrder = 1, Parent = inputZone })
	local input = make("TextBox", {
		Name = "Answer",
		Size = UDim2.new(1, -164, 1, 0),
		BackgroundColor3 = T.bg,
		TextColor3 = T.text,
		PlaceholderText = "Type a player's name…",
		PlaceholderColor3 = T.muted,
		FontFace = F.bodyBold,
		TextSize = 24,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = inputRow,
	}, { Kit.corner(14), Kit.pad(0, 18) })
	local inputStroke = Kit.stroke(T.line, 2)
	inputStroke.Parent = input
	input.Focused:Connect(function()
		Kit.tween(inputStroke, 0.2, { Color = T.lime })
	end)
	input.FocusLost:Connect(function()
		Kit.tween(inputStroke, 0.2, { Color = T.line })
	end)
	local lockButton = Kit.button("LOCK IN", "primary")
	lockButton.AnchorPoint = Vector2.new(1, 0)
	lockButton.Position = UDim2.fromScale(1, 0)
	lockButton.Size = UDim2.new(0, 150, 1, 0)
	lockButton.Parent = inputRow
	local hint = Kit.text({
		Text = "",
		FontFace = F.bodyBold,
		TextSize = 16,
		TextColor3 = T.muted,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 2,
		Parent = inputZone,
	})
	local HINT = "One answer per clue. Typos and missing accents are fine."

	-- zone 2: locked in
	local lockedZone = make("Frame", {
		Size = UDim2.new(1, 0, 0, 104),
		BackgroundColor3 = T.panel2,
		BorderSizePixel = 0,
		LayoutOrder = 6,
		Visible = false,
		Parent = card,
	}, { Kit.corner(16), Kit.stroke(T.lime, 2, 0.3), Kit.pad(16, 20) })
	local lockedChip = Kit.chip("LOCKED IN", T.lime, true)
	lockedChip.Parent = lockedZone
	local lockedName = Kit.text({ Text = "", FontFace = F.display, TextSize = 30, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 36), TextTruncate = Enum.TextTruncate.AtEnd, Parent = lockedZone })
	local lockedWait = Kit.text({ Text = "", TextSize = 15, TextColor3 = T.muted, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.6, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = lockedZone })

	-- zone 3: reveal
	local revealZone = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 7, Visible = false, Parent = card }, {
		Kit.list(Enum.FillDirection.Vertical, 8),
	})
	local revealList = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = revealZone }, {
		Kit.list(Enum.FillDirection.Vertical, 6),
	})
	local alsoLabel = Kit.text({ Text = "ALSO RIGHT", FontFace = F.heading, TextSize = 13, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 2, Parent = revealZone })
	local alsoChips = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, Parent = revealZone }, {
		Kit.list(Enum.FillDirection.Horizontal, 6, { Wraps = true }),
	})

	-- PLAYER STRIP --------------------------------------------------------------
	local strip = make("ScrollingFrame", {
		Name = "Players",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.new(1, -40, 0, 112),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		Parent = root,
	}, {
		Kit.list(Enum.FillDirection.Horizontal, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})

	-- OVERLAYS ----------------------------------------------------------------
	local overlay = make("CanvasGroup", {
		Name = "Overlay",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.panel,
		BackgroundTransparency = 0.05,
		Visible = false,
		Parent = root,
	}, {
		Kit.corner(22),
		Kit.stroke(T.line, 1, 0.4),
		make("UISizeConstraint", { MaxSize = Vector2.new(620, math.huge) }),
		Kit.pad(28, 32),
		Kit.list(Enum.FillDirection.Vertical, 14, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local overlayKicker = Kit.chip("", T.lime)
	overlayKicker.LayoutOrder = 1
	overlayKicker.Parent = overlay
	local overlayTitle = Kit.text({
		Text = "",
		FontFace = F.display,
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = overlay,
	})
	local overlayBody = Kit.text({
		Text = "",
		TextSize = 18,
		TextColor3 = T.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
		Parent = overlay,
	})
	local podium = make("Frame", {
		Size = UDim2.new(1, 0, 0, 220),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Visible = false,
		Parent = overlay,
	}, {
		Kit.list(Enum.FillDirection.Horizontal, 12, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	local soloInstead = Kit.button("PLAY SOLO WHILE YOU WAIT", "dark")
	soloInstead.Size = UDim2.new(1, 0, 0, 52)
	soloInstead.LayoutOrder = 5
	soloInstead.Parent = overlay

	local countdown = make("CanvasGroup", {
		Name = "Countdown",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(420, 260),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = root,
	})
	local countdownLabel = Kit.text({ Text = "", FontFace = F.heading, TextSize = 22, TextColor3 = T.muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30), Parent = countdown })
	local countdownNumber = Kit.text({
		Text = "",
		FontFace = F.display,
		TextSize = 160,
		TextColor3 = T.lime,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 30),
		Size = UDim2.new(1, 0, 0, 200),
		Parent = countdown,
	})

	local confettiLayer = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, Parent = root })

	-- toast for answer feedback
	local toast = Kit.text({
		Text = "",
		FontFace = F.bodyBold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		AutomaticSize = Enum.AutomaticSize.XY,
		TextWrapped = false,
		BackgroundColor3 = T.bad,
		Visible = false,
		Parent = root,
	})
	Kit.corner().Parent = toast
	Kit.pad(10, 18).Parent = toast

	---------------------------------------------------------------------------
	-- Behaviour
	---------------------------------------------------------------------------
	local current: Types.State = { phase = "lobby", round = 0, question = 0, questionsPerRound = Config.QUESTIONS_PER_ROUND, rows = {} }
	local me = 0
	local lastWhole = -1
	local toastToken = 0

	local function showToast(message: string, color: Color3)
		toastToken += 1
		local token = toastToken
		toast.Text = message
		toast.BackgroundColor3 = color
		toast.TextColor3 = if color == T.bad then T.text else T.ink
		toast.Visible = true
		Kit.pop(toast, 0.8)
		task.delay(2.2, function()
			if toastToken == token then
				toast.Visible = false
			end
		end)
	end

	local function confetti(amount: number)
		local colors = { T.lime, T.mint, T.text, T.gold, Color3.fromRGB(120, 160, 255) }
		for _ = 1, amount do
			local size = math.random(6, 12)
			local piece = make("Frame", {
				Size = UDim2.fromOffset(size, size * 1.6),
				Position = UDim2.new(math.random(), 0, 0, -20),
				BackgroundColor3 = colors[math.random(1, #colors)],
				BorderSizePixel = 0,
				Rotation = math.random(0, 360),
				Parent = confettiLayer,
			})
			local fall = 1.8 + math.random() * 1.6
			Kit.tween(piece, fall, {
				Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.05, 0),
				Rotation = piece.Rotation + math.random(-540, 540),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(fall, function()
				piece:Destroy()
			end)
		end
	end

	local function renderPips(s: Types.State)
		for i, pip in pipFrames do
			local done = i < s.question or (i == s.question and s.phase == "reveal") or s.phase == "roundEnd"
			local now = i == s.question and s.phase == "question"
			Kit.tween(pip, 0.25, {
				BackgroundColor3 = if done then T.lime elseif now then T.text else T.line,
				Size = UDim2.fromOffset(if now then 40 else 26, 6),
			})
		end
	end

	local function renderStrip(s: Types.State)
		Kit.clear(strip)
		for rank, row in s.rows do
			local isMe = row.userId == me
			local ringColor = if s.phase == "question" and row.answered then T.good elseif isMe then T.lime else T.line
			local cardFrame = make("Frame", {
				Size = UDim2.fromOffset(118, 108),
				BackgroundColor3 = if row.isWinner then T.lime else T.panel,
				BackgroundTransparency = if row.isWinner then 0 else 0.15,
				LayoutOrder = rank,
				Parent = strip,
			}, { Kit.corner(16), Kit.stroke(if isMe then T.lime else T.line, if isMe then 2 else 1, if isMe then 0 else 0.5) })
			local av = Kit.avatar(row.userId, row.name, 48, ringColor)
			av.AnchorPoint = Vector2.new(0.5, 0)
			av.Position = UDim2.new(0.5, 0, 0, 10)
			av.Parent = cardFrame
			if s.phase == "question" and row.answered then
				local tick = Kit.text({ Text = "✓", FontFace = F.display, TextSize = 14, TextColor3 = T.ink, BackgroundColor3 = T.good, BackgroundTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0.5, 12, 0, 40), Parent = cardFrame })
				Kit.corner().Parent = tick
			end
			local textColor = if row.isWinner then T.ink else T.text
			Kit.text({ Text = row.name, FontFace = F.bodyBold, TextSize = 15, TextColor3 = textColor, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(6, 62), Size = UDim2.new(1, -12, 0, 18), Parent = cardFrame })
			Kit.text({ Text = `{row.score} pts`, FontFace = F.heading, TextSize = 14, TextColor3 = if row.isWinner then T.ink else T.lime, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 18), Parent = cardFrame })
			if s.mode == "online" then
				Kit.text({ Text = `#{rank}`, FontFace = F.heading, TextSize = 13, TextColor3 = if row.isWinner then T.ink else T.muted, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(30, 16), Parent = cardFrame })
				if row.wins > 0 then
					Kit.text({ Text = `🏆{row.wins}`, TextSize = 13, TextColor3 = textColor, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(40, 16), Parent = cardFrame })
				end
			end
		end
	end

	local function revealRow(order: number, r: Types.RevealRow)
		local isMe = r.userId == me
		local row = make("Frame", {
			Size = UDim2.new(1, 0, 0, 56),
			BackgroundColor3 = if r.correct then T.good else T.panel2,
			BackgroundTransparency = if r.correct then 0.85 else 0.2,
			LayoutOrder = order,
			Parent = revealList,
		}, { Kit.corner(14), Kit.stroke(if r.correct then T.good else T.line, if isMe then 2 else 1, if isMe then 0 else 0.5), Kit.pad(8, 12) })
		local av = Kit.avatar(r.userId, r.name, 40)
		av.Parent = row
		Kit.text({ Text = r.name, FontFace = F.bodyBold, TextSize = 13, TextColor3 = T.muted, Position = UDim2.fromOffset(52, 0), Size = UDim2.new(1, -200, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = row })
		Kit.text({
			Text = r.answer or "No answer",
			FontFace = F.heading,
			TextSize = 19,
			TextColor3 = if r.answer then T.text else T.muted,
			Position = UDim2.fromOffset(52, 16),
			Size = UDim2.new(1, -200, 0, 24),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			Parent = row,
		})
		local right = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(150, 40), BackgroundTransparency = 1, Parent = row }, {
			Kit.list(Enum.FillDirection.Horizontal, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }),
		})
		if r.unique then
			local c = Kit.chip("UNIQUE", T.mint)
			c.LayoutOrder = 1
			c.Parent = right
		end
		Kit.text({
			Text = if r.correct then `+{r.points}` else "✗",
			FontFace = F.display,
			TextSize = 22,
			TextColor3 = if r.correct then T.good else T.bad,
			TextXAlignment = Enum.TextXAlignment.Right,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 30),
			TextWrapped = false,
			LayoutOrder = 2,
			Parent = right,
		})
		Kit.pop(row, 0.92)
	end

	local function podiumColumn(order: number, place: number, row: Types.TableRow)
		local heights = { 120, 90, 70 }
		local col = make("Frame", { Size = UDim2.fromOffset(130, 220), BackgroundTransparency = 1, LayoutOrder = order, Parent = podium })
		local av = Kit.avatar(row.userId, row.name, if place == 1 then 64 else 52, if place == 1 then T.gold else T.line)
		av.AnchorPoint = Vector2.new(0.5, 1)
		av.Position = UDim2.new(0.5, 0, 1, -(heights[place] + 26))
		av.Parent = col
		if place == 1 and row.isWinner then
			Kit.text({ Text = "👑", TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(heights[place] + 26 + 60)), Size = UDim2.fromOffset(40, 32), Parent = col })
		end
		Kit.text({ Text = row.name, FontFace = F.bodyBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -(heights[place] + 4)), Size = UDim2.new(1, 0, 0, 20), Parent = col })
		local block = make("Frame", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundColor3 = if place == 1 then T.lime else T.panel2,
			BorderSizePixel = 0,
			Parent = col,
		}, { Kit.corner(12) })
		Kit.text({ Text = tostring(place), FontFace = F.display, TextSize = 34, TextColor3 = if place == 1 then T.ink else T.text, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6), Parent = block })
		Kit.text({ Text = `{row.score} pts`, FontFace = F.heading, TextSize = 14, TextColor3 = if place == 1 then T.ink else T.muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 46), Parent = block })
		Kit.tween(block, 0.6 + order * 0.1, { Size = UDim2.new(1, 0, 0, heights[place]) }, Enum.EasingStyle.Back)
	end

	local function showOverlay(kicker: string?, title: string, body: string, withPodium: boolean, withButton: boolean)
		overlayKicker.Visible = kicker ~= nil
		overlayKicker.Text = kicker or ""
		overlayTitle.Text = title
		overlayBody.Text = body
		overlayBody.Visible = body ~= ""
		podium.Visible = withPodium
		soloInstead.Visible = withButton
		Kit.show(overlay, true)
	end

	local function setZone(zone: "input" | "locked" | "reveal")
		inputZone.Visible = zone == "input"
		lockedZone.Visible = zone == "locked"
		revealZone.Visible = zone == "reveal"
	end

	local function answeredCount(s: Types.State): (number, number)
		local done = 0
		for _, row in s.rows do
			if row.answered then
				done += 1
			end
		end
		return done, #s.rows
	end

	local function render(s: Types.State, myUserId: number, prev: Types.State)
		me = myUserId
		current = s
		local mode = if s.mode == "solo" then "SOLO" else "ONLINE"
		roundLabel.Text = if s.round > 0 then `{mode}  ·  ROUND {s.round}` else mode
		renderPips(s)
		renderStrip(s)

		local inCard = s.phase == "question" or s.phase == "reveal"
		local newQuestion = s.phase == "question" and (prev.phase ~= "question" or prev.question ~= s.question)
		local newReveal = s.phase == "reveal" and prev.phase ~= "reveal"
		local newPhase = s.phase ~= prev.phase

		-- clue card
		if inCard then
			card.Visible = true
			if newQuestion then
				Kit.clear(categoryHolder)
				local chip = Kit.chip(s.category or "FOOTBALL", T.lime)
				chip.Parent = categoryHolder
				questionCount.Text = `CLUE {s.question} OF {s.questionsPerRound}`
				prompt.Text = s.prompt or ""
				meta.Text = `{s.answersPossible or 0} right answers in our list`
				input.Text = ""
				hint.Text = HINT
				hint.TextColor3 = T.muted
				card.Position = UDim2.new(0.5, 0, 0, 160)
				Kit.tween(card, 0.45, { Position = UDim2.new(0.5, 0, 0, 132) })
				Kit.pop(card, 0.96)
				Kit.sound("go")
				task.defer(function()
					input:CaptureFocus()
				end)
			end
		else
			card.Visible = false
		end

		if s.phase == "question" then
			if s.myAnswer then
				local wasLocked = lockedZone.Visible
				setZone("locked")
				lockedName.Text = s.myAnswer
				if not wasLocked then
					Kit.pop(lockedZone, 0.9)
				end
				if s.mode == "solo" then
					lockedWait.Text = "Revealing…"
				else
					local done, total = answeredCount(s)
					lockedWait.Text = if done >= total then "Everyone's in!" else `Waiting for others  ·  {done}/{total} answered`
				end
			else
				setZone("input")
			end
		elseif s.phase == "reveal" then
			setZone("reveal")
			if newReveal then
				Kit.clear(revealList)
				-- Show up to 4 answers (always including yours) so the card fits the screen.
				local all = s.results or {}
				local results: { Types.RevealRow } = {}
				for i = 1, math.min(4, #all) do
					results[i] = all[i]
				end
				local mine: Types.RevealRow? = nil
				for _, r in all do
					if r.userId == me then
						mine = r
					end
				end
				if mine and #all > 4 and not table.find(results, mine) then
					results[4] = mine
				end
				for i, r in results do
					task.delay((i - 1) * 0.12, function()
						if current.phase == "reveal" then
							revealRow(i, r)
						end
					end)
					if r.userId == me then
						Kit.sound(if r.correct then "good" else "bad")
					end
				end
				Kit.clear(alsoChips)
				local examples = s.examples or {}
				alsoLabel.Visible = #examples > 0
				for i, name in examples do
					local c = Kit.chip(name, T.text)
					c.LayoutOrder = i
					c.Parent = alsoChips
				end
			end
		end

		-- overlays
		if s.phase == "countdown" then
			countdownLabel.Text = `ROUND {s.round}`
			Kit.show(countdown, true)
		else
			countdown.Visible = false
		end

		if s.phase == "waiting" then
			local needed = s.needed or 1
			showOverlay("ONLINE", "Waiting for players", `Need {needed} more player{if needed == 1 then "" else "s"} to kick off. Invite a friend, or warm up in solo.`, false, true)
		elseif s.phase == "roundEnd" then
			if newPhase then
				Kit.clear(podium)
			end
			if s.mode == "solo" then
				local score = if s.rows[1] then s.rows[1].score else 0
				showOverlay(
					if s.newBest then "NEW BEST!" else "FULL TIME",
					`{score} points`,
					`Best this session: {s.best or score}\nNext round starts in a moment.`,
					false,
					false
				)
				if newPhase and s.newBest then
					confetti(80)
					Kit.sound("win")
				end
			else
				local winners = s.winners or {}
				local title = if #winners == 0 then "No winner this time" elseif #winners == 1 then `{winners[1]} wins the round!` else "Shared win!"
				showOverlay("FULL TIME", title, if #winners > 0 then "+1 win to the top of the table. Next round starts soon." else "Nobody scored. Next round starts soon.", true, false)
				if newPhase then
					-- podium order: 2nd, 1st, 3rd
					local order = { 2, 1, 3 }
					for slot, place in order do
						local row = s.rows[place]
						if row then
							podiumColumn(slot, place, row)
						end
					end
					confetti(if #winners > 0 then 120 else 0)
					Kit.sound("win")
				end
			end
		else
			Kit.show(overlay, false)
		end
	end

	local function onResult(result: Types.AnswerResult)
		if result.verdict == "locked" then
			Kit.sound("lock")
			return
		end
		local color = if result.verdict == "unknown" or result.verdict == "ambiguous" then T.bad else T.warn
		hint.Text = result.text
		hint.TextColor3 = color
		Kit.shake(input)
		Kit.sound("bad")
		if not inputZone.Visible then
			showToast(result.text, color)
		end
		task.defer(function()
			if current.phase == "question" and not current.myAnswer then
				input:CaptureFocus()
			end
		end)
	end

	local function tick()
		local s = current
		local endsAt = s.endsAt
		if not endsAt or s.phase == "lobby" or s.phase == "waiting" then
			timerBadge.Visible = false
			return
		end
		timerBadge.Visible = true
		local left = math.max(0, endsAt - Workspace:GetServerTimeNow())
		local fraction = math.clamp(left / math.max(1, s.duration or 1), 0, 1)
		local whole = math.ceil(left)
		timerText.Text = tostring(whole)
		local color = if s.phase == "question" then timerColor(fraction) else T.muted
		timerText.TextColor3 = color
		timerStroke.Color = color
		barFill.Size = UDim2.fromScale(fraction, 1)
		barFill.BackgroundColor3 = color
		if whole ~= lastWhole then
			lastWhole = whole
			if s.phase == "question" and whole <= 5 and whole > 0 then
				Kit.pop(timerBadge, 1.15)
				if not s.myAnswer then
					Kit.sound("tick")
				end
			elseif s.phase == "countdown" then
				countdownNumber.Text = if whole > 0 then tostring(whole) else "GO!"
				Kit.pop(countdownNumber, 1.4)
				Kit.sound(if whole > 0 then "tick" else "go")
			end
		end
	end

	return {
		root = root,
		leave = leave,
		input = input,
		lockButton = lockButton,
		soloInstead = soloInstead,
		render = render,
		onResult = onResult,
		tick = tick,
	}
end

return Hud
