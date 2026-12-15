--!strict
--[[
	Tutorial: five quick cards (about 30 seconds) that teach a new player
	how Fillion works:

	  1. the clue          name a footballer who fits it, 30 seconds
	  2. one answer        type it, LOCK IN, no take-backs
	  3. autocorrect       typos and surnames get "Did you mean…?" + Confirm
	  4. trophies          the more niche the pick, the bigger the trophy
	  5. how to win        top the table; online, solo, party and duel

	It opens by itself the first time someone plays, and from the "?" button
	in the lobby any time after. Only shows things: finishing it tells the
	server, which saves it (and gives a small thank-you once).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Parent.Kit)
local Responsive = require(script.Parent.Parent.Responsive)
local Trophy = require(script.Parent.Parent.Trophy)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Tutorial = {}

export type Tutorial = {
	root: CanvasGroup,
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
}

export type Deps = {
	finished: () -> (), -- reached the end (or skipped)
	practice: () -> (), -- "Play a practice round"
}

type Step = {
	kicker: string,
	title: string,
	body: string,
	draw: (stage: Frame, alive: () -> boolean) -> (),
}

-- A pretend answer box with text typed into it, letter by letter.
local function fakeInput(parent: Instance, text: string, alive: () -> boolean, order: number, button: string?): Frame
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	local box = make("Frame", {
		Size = UDim2.new(1, if button then -146 else 0, 1, 0),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = row,
	}, { Kit.corner(), Kit.stroke(T.line, 1, 0.8), Kit.pad(0, 18) })
	local typed = Kit.text({ Text = "", FontFace = F.bodyBold, TextSize = 19, Size = UDim2.fromScale(1, 1), TextWrapped = false, Parent = box })
	if button then
		local b = Kit.button(button, "primary")
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.fromScale(1, 0)
		b.Size = UDim2.new(0, 132, 1, 0)
		b.TextSize = 16
		b.Active = false
		b.Parent = row
	end
	task.spawn(function()
		while alive() do
			for i = 1, #text do
				if not alive() then
					return
				end
				typed.Text = string.sub(text, 1, i) .. "|"
				task.wait(0.09)
			end
			typed.Text = text
			task.wait(2.2)
		end
	end)
	return row
end

local function clueCard(parent: Instance, order: number, alive: () -> boolean)
	local card = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.panel2,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(18), Kit.stroke(T.line, 1, 0.88), Kit.pad(14, 18), Kit.list(Enum.FillDirection.Vertical, 8) })
	local chip = Kit.chip("CLUBS", T.mint)
	chip.LayoutOrder = 1
	chip.Parent = card
	Kit.text({ Text = "Name a player who has played for Arsenal", FontFace = F.display, TextSize = 24, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = card })
	local track = make("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = T.edge, BorderSizePixel = 0, LayoutOrder = 3, Parent = card }, { Kit.corner() })
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.lime, BorderSizePixel = 0, Parent = track }, { Kit.corner() })
	task.spawn(function()
		while alive() do
			fill.Size = UDim2.fromScale(1, 1)
			Kit.tween(fill, 4, { Size = UDim2.fromScale(0.05, 1) }, Enum.EasingStyle.Linear)
			task.wait(4.3)
		end
	end)
end

local STEPS: { Step } = {
	{
		kicker = "1 · THE CLUE",
		title = "Name a footballer who fits the clue",
		body = `Each round is {Config.QUESTIONS_PER_ROUND} clues like this one. You get {Config.QUESTION_SECONDS} seconds for each.`,
		draw = function(stage, alive)
			clueCard(stage, 1, alive)
		end,
	},
	{
		kicker = "2 · ONE ANSWER",
		title = "One shot per clue",
		body = "Type a player and press LOCK IN. There are no take-backs, so pick well!",
		draw = function(stage, alive)
			fakeInput(stage, "Bukayo Saka", alive, 1, "LOCK IN")
			local locked = Kit.chip("✓  LOCKED IN", T.good)
			locked.LayoutOrder = 2
			locked.Parent = stage
		end,
	},
	{
		kicker = "3 · TYPOS ARE FINE",
		title = "Not sure of the spelling? Just try",
		body = "Misspell a name, or type only a surname, and we'll ask \"Did you mean…?\". Tap the right player to confirm. It doesn't use up your answer.",
		draw = function(stage, alive)
			fakeInput(stage, "aubamayang", alive, 1, "LOCK IN")
			local card = make("Frame", {
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = T.panel2,
				BackgroundTransparency = 0.2,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				Parent = stage,
			}, { Kit.corner(18), Kit.stroke(T.lime, 1, 0.5), Kit.pad(10, 14), Kit.list(Enum.FillDirection.Vertical, 6) })
			Kit.text({ Text = "Did you mean…", FontFace = F.heading, TextSize = 15, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, Parent = card })
			local b = Kit.button("✓  Pierre-Emerick Aubameyang", "primary")
			b.AutomaticSize = Enum.AutomaticSize.X
			b.Size = UDim2.fromOffset(0, 42)
			b.TextSize = 16
			b.LayoutOrder = 2
			b.Active = false
			Kit.pad(0, 18).Parent = b
			b.Parent = card
			-- a gentle pulse on the confirm button
			task.spawn(function()
				local scale = Kit.scaleOf(b)
				while alive() do
					Kit.tween(scale, 0.5, { Scale = 1.05 }, Enum.EasingStyle.Sine)
					task.wait(0.6)
					Kit.tween(scale, 0.5, { Scale = 1 }, Enum.EasingStyle.Sine)
					task.wait(0.9)
				end
			end)
		end,
	},
	{
		kicker = "4 · TROPHIES",
		title = "Niche picks win bigger trophies",
		body = `Every right answer wins a trophy. A household name gets {Config.TIERS[1].name} ({Config.TIERS[1].points} pts); a real deep cut can win the {Config.TIERS[#Config.TIERS].name} ({Config.TIERS[#Config.TIERS].points} pts).`,
		draw = function(stage, _alive)
			local row = make("Frame", { Size = UDim2.new(1, 0, 0, if Responsive.compact then 118 else 150), BackgroundTransparency = 1, LayoutOrder = 1, Parent = stage }, {
				Kit.list(Enum.FillDirection.Horizontal, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom }),
			})
			local top = #Config.TIERS
			local picks = { 1, math.ceil(top / 3), math.ceil(top * 2 / 3), top }
			local tallest = if Responsive.compact then 84 else 110
			for i, tier in picks do
				local size = math.floor(tallest * (0.5 + 0.5 * (i / #picks)))
				local col = make("Frame", { Size = UDim2.fromOffset(110, size + 38), BackgroundTransparency = 1, LayoutOrder = i, Parent = row })
				local cup = Trophy.build(math.min(tier, Trophy.TOP_TIER), size)
				cup.AnchorPoint = Vector2.new(0.5, 0)
				cup.Position = UDim2.fromScale(0.5, 0)
				cup.Parent = col
				local t = Config.TIERS[tier]
				Kit.text({ Text = `{t.name}\n<b>{t.points} pts</b>`, RichText = true, TextSize = 12, TextColor3 = t.color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 34), Parent = col })
				Kit.pop(col, 0.6)
			end
			local scale = make("Frame", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 2, Parent = stage })
			Kit.text({ Text = "← household name", TextSize = 13, TextColor3 = T.muted, Size = UDim2.fromScale(0.5, 1), Parent = scale })
			Kit.text({ Text = "deep cut →", TextSize = 13, TextColor3 = T.gold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), Parent = scale })
		end,
	},
	{
		kicker = "5 · WIN",
		title = "Top the table to win the round",
		body = "Play online against everyone here, practise solo, or bring your friends: make a PARTY or challenge someone to a 1v1 DUEL.",
		draw = function(stage, _alive)
			local row = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = stage }, {
				Kit.list(Enum.FillDirection.Horizontal, 8, { Wraps = true, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			})
			local modes: { { text: string, color: Color3 } } = {
				{ text = "🌍  ONLINE", color = T.lime },
				{ text = "🎯  SOLO", color = T.mint },
				{ text = "👥  PARTY", color = T.violet },
				{ text = "⚔️  DUEL", color = T.warn },
			}
			for i, m in modes do
				local chip = Kit.chip(m.text, m.color)
				chip.TextSize = 16
				chip.LayoutOrder = i
				chip.Parent = row
				Kit.pop(chip, 0.7)
			end
		end,
	},
}

function Tutorial.build(parent: Instance, deps: Deps): Tutorial
	local root = make("CanvasGroup", {
		Name = "Tutorial",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 30,
		Parent = parent,
	})
	Responsive.fit(root)
	local dim = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, Active = true, Parent = root })
	Responsive.bleed(dim)

	local panel = Kit.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(700, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.06,
		Active = true,
		Parent = root,
	})
	local pad = Kit.pad(22, 26)
	pad.Parent = panel
	local list = Kit.list(Enum.FillDirection.Vertical, 12)
	list.Parent = panel

	-- top row: progress dots and Skip
	local topRow = make("Frame", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = 1, Parent = panel })
	local dots = make("Frame", { Size = UDim2.new(0.6, 0, 1, 0), BackgroundTransparency = 1, Parent = topRow }, {
		Kit.list(Enum.FillDirection.Horizontal, 6, { VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	local dotFrames: { Frame } = {}
	for i = 1, #STEPS do
		dotFrames[i] = make("Frame", { Size = UDim2.fromOffset(10, 10), BackgroundColor3 = T.edge, BorderSizePixel = 0, LayoutOrder = i, Parent = dots }, { Kit.corner() })
	end
	local skip = Kit.button("Skip", "ghost")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.fromScale(1, 0)
	skip.Size = UDim2.fromOffset(84, 36)
	skip.TextSize = 15
	skip.Parent = topRow

	local kicker = Kit.text({ Text = "", FontFace = F.heading, TextSize = 14, TextColor3 = T.lime, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 2, Parent = panel })
	local title = Kit.text({ Text = "", FontFace = F.display, TextSize = 30, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = panel })
	local stage = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 4, Parent = panel }, {
		Kit.list(Enum.FillDirection.Vertical, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		Kit.pad(4, 0, 4, 0),
	})
	local body = Kit.text({ Text = "", TextSize = 18, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5, Parent = panel })

	local buttons = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = 6, Parent = panel }, {
		Kit.list(Enum.FillDirection.Horizontal, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Right }),
	})
	local back = Kit.button("Back", "dark")
	back.Size = UDim2.fromOffset(110, 48)
	back.TextSize = 16
	back.LayoutOrder = 1
	back.Parent = buttons
	local done = Kit.button("Got it", "dark")
	done.Size = UDim2.fromOffset(120, 48)
	done.TextSize = 16
	done.LayoutOrder = 2
	done.Parent = buttons
	local nextButton = Kit.button("Next  →", "primary")
	nextButton.Size = UDim2.fromOffset(150, 48)
	nextButton.TextSize = 17
	nextButton.LayoutOrder = 3
	nextButton.Parent = buttons

	local step = 1
	local opened = false
	local drawToken = 0

	local function render()
		drawToken += 1
		local token = drawToken
		local function alive(): boolean
			return opened and drawToken == token
		end
		local s = STEPS[step]
		kicker.Text = s.kicker
		title.Text = s.title
		body.Text = s.body
		Kit.clear(stage)
		s.draw(stage, alive)
		for i, dot in dotFrames do
			dot.BackgroundColor3 = if i <= step then T.lime else T.edge
			dot.Size = UDim2.fromOffset(if i == step then 26 else 10, 10)
		end
		local last = step == #STEPS
		back.Visible = step > 1
		done.Visible = last
		skip.Visible = not last
		nextButton.Text = if last then "Play a practice round" else "Next  →"
		nextButton.Size = UDim2.fromOffset(if last then 240 else 150, nextButton.Size.Y.Offset)
		Kit.pop(stage, 0.96)
	end

	local function close()
		if not opened then
			return
		end
		opened = false
		drawToken += 1
		Kit.show(root, false)
		deps.finished()
	end

	nextButton.Activated:Connect(function()
		if step < #STEPS then
			step += 1
			render()
			Kit.sound("tick")
		else
			close()
			deps.practice()
		end
	end)
	back.Activated:Connect(function()
		if step > 1 then
			step -= 1
			render()
		end
	end)
	done.Activated:Connect(close)
	skip.Activated:Connect(close)

	-- Phones: the card fills the height, with tighter type and taller buttons.
	Responsive.watch(function()
		local compact = Responsive.compact
		local width = math.min(700, Responsive.width - (if compact then 24 else 80))
		panel.Size = UDim2.fromOffset(width, 0)
		pad.PaddingTop = UDim.new(0, if compact then 14 else 22)
		pad.PaddingBottom = pad.PaddingTop
		list.Padding = UDim.new(0, if compact then 8 else 12)
		title.TextSize = if compact then 24 else 30
		body.TextSize = if compact then 16 else 18
		local h = if Responsive.touch then 52 else 48
		buttons.Size = UDim2.new(1, 0, 0, h)
		for _, b in { back, done, nextButton } do
			b.Size = UDim2.fromOffset(b.Size.X.Offset, h)
		end
		skip.Size = UDim2.fromOffset(84, if Responsive.touch then 44 else 36)
		topRow.Size = UDim2.new(1, 0, 0, skip.Size.Y.Offset)
		if opened then
			render()
		end
	end)

	return {
		root = root,
		open = function()
			step = 1
			opened = true
			Kit.show(root, true)
			render()
		end,
		close = close,
		isOpen = function()
			return opened
		end,
	}
end

return Tutorial
