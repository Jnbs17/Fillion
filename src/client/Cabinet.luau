--!strict
--[[
	Cabinet: the trophy cabinet shown after every clue.

	Each player's answer gets its own glass compartment. One by one the doors
	slide open, a trophy rises onto the shelf, the rarity meter fills up and
	the points count in. Wrong answers get an empty shelf.

	The rarer the answer, the bigger the trophy (Config.TIERS):
	County Cup -> Regional Shield -> Second Tier -> Top Flight
	-> Continental Shield -> Continental Cup -> World Crown
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Kit = require(script.Parent.Kit)
local Responsive = require(script.Parent.Responsive)
local Trophy = require(script.Parent.Trophy)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Cabinet = {}

local MAX_SHOWN = 5
local CABINET_HEIGHT = 340 -- on big screens; shorter on phones (see layout)
local CASE_TOP = Color3.fromRGB(24, 29, 42)
local CASE_BOTTOM = Color3.fromRGB(8, 10, 16)

-- Cabinet skins (cosmetics): every built cabinet follows the equipped skin.
type Skinnable = { body: UIGradient, led: UIGradient }
local built: { Skinnable } = {}
local skin: { top: Color3, bottom: Color3, led: Color3? } = { top = CASE_TOP, bottom = CASE_BOTTOM, led = nil }

local function applySkin(target: Skinnable)
	target.body.Color = ColorSequence.new(skin.top, skin.bottom)
	local accent = skin.led
	target.led.Color = if accent
		then ColorSequence.new({ ColorSequenceKeypoint.new(0, accent), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, accent) })
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.violet),
			ColorSequenceKeypoint.new(0.33, T.lime),
			ColorSequenceKeypoint.new(0.67, T.mint),
			ColorSequenceKeypoint.new(1, T.violet),
		})
end

-- led = nil keeps the standard rainbow strip.
function Cabinet.setSkin(top: Color3, bottom: Color3, led: Color3?)
	skin = { top = top, bottom = bottom, led = led }
	for _, target in built do
		applySkin(target)
	end
end

export type Cabinet = {
	root: CanvasGroup,
	play: (results: { Types.RevealRow }, prompt: string, examples: { string }, myUserId: number, onBigWin: (tier: number) -> ()) -> (),
	hide: () -> (),
	layout: (top: number) -> (),
}

-- Count a number up in a label: "+0" ... "+65"
local function countUp(label: TextLabel, target: number, seconds: number)
	task.spawn(function()
		local steps = 12
		for i = 1, steps do
			if not label.Parent then
				return
			end
			label.Text = `+{math.floor(target * i / steps + 0.5)}`
			task.wait(seconds / steps)
		end
	end)
end

function Cabinet.build(parent: Instance): Cabinet
	local root = make("CanvasGroup", {
		Name = "Cabinet",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 124),
		Size = UDim2.new(0.96, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	}, {
		make("UISizeConstraint", { MaxSize = Vector2.new(960, math.huge) }),
		Kit.list(Enum.FillDirection.Vertical, 12, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})

	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, Parent = root }, {
		Kit.list(Enum.FillDirection.Vertical, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})
	local chip = Kit.chip("🏆  TROPHY CABINET", T.gold)
	chip.LayoutOrder = 1
	chip.Parent = header
	local promptLabel = Kit.text({
		Text = "",
		FontFace = F.heading,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = header,
	})

	-- the cabinet: dark metal and glass with an LED strip along the top
	local frame = make("Frame", {
		Size = UDim2.new(1, 0, 0, CABINET_HEIGHT),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = root,
	}, {
		Kit.corner(26),
		make("UIGradient", { Name = "Body", Rotation = 90, Color = ColorSequence.new(CASE_TOP, CASE_BOTTOM) }),
		Kit.stroke(T.line, 1, 0.85),
		Kit.pad(16),
	})
	local led = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -10),
		Size = UDim2.new(0.6, 0, 0, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = frame,
	}, { Kit.corner() })
	local ledGradient = Kit.gradient({ T.violet, T.lime, T.mint, T.violet }, 0)
	ledGradient.Parent = led
	Kit.shimmer(ledGradient, 2.5)
	local skinnable: Skinnable = { body = frame:FindFirstChild("Body") :: UIGradient, led = ledGradient }
	table.insert(built, skinnable)
	applySkin(skinnable)
	local shelves = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = frame }, {
		Kit.list(Enum.FillDirection.Horizontal, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})

	local alsoLabel = Kit.text({ Text = "ALSO RIGHT", FontFace = F.heading, TextSize = 13, TextColor3 = T.muted, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 3, Parent = root })
	local alsoChips = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 4, Parent = root }, {
		Kit.list(Enum.FillDirection.Horizontal, 6, { Wraps = true, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
	})

	local playToken = 0
	local cabinetHeight = CABINET_HEIGHT

	-- `top` is the first free y under the top bar. Phones get a shorter cabinet
	-- so the "also right" answers still fit underneath.
	local function layout(top: number)
		root.Position = UDim2.new(0.5, 0, 0, top + 10)
		local room = Responsive.height - (top + 10) - 190 -- header, gaps and "also right" chips
		cabinetHeight = math.floor(math.clamp(room, 220, CABINET_HEIGHT))
		frame.Size = UDim2.new(1, 0, 0, cabinetHeight)
		promptLabel.TextSize = if Responsive.compact then 18 else 20
	end

	local function compartment(order: number, count: number, r: Types.RevealRow, isMe: boolean, trophyPx: number, token: number, onBigWin: (number) -> ())
		local tierInfo = if r.tier > 0 then Config.TIERS[r.tier] else nil
		local accent = if tierInfo then tierInfo.color else T.muted

		local slot = make("Frame", {
			Size = UDim2.new(1 / count, -10, 1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = shelves,
		})

		-- glass case
		local glass = make("Frame", {
			Size = UDim2.new(1, 0, 0.62, 0),
			BackgroundColor3 = Color3.fromRGB(16, 24, 40),
			BackgroundTransparency = 0.15,
			ClipsDescendants = true,
			BorderSizePixel = 0,
			Parent = slot,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 16) }),
		})
		local caseStroke = make("UIStroke", {
			Color = if r.tier >= 5 then T.gold elseif isMe then T.lime else Color3.fromRGB(180, 200, 230),
			Thickness = if r.tier >= 5 or isMe then 2 else 1,
			Transparency = if r.tier >= 5 or isMe then 0 else 0.7,
			Parent = glass,
		})
		if r.tier >= #Config.TIERS - 1 then
			-- rare cases get an animated gold frame
			local g = Kit.gradient({ T.gold, Color3.new(1, 1, 1), T.gold }, 45)
			g.Parent = caseStroke
			Kit.shimmer(g, 1.5)
		end
		-- spotlight from the top of the case
		make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			Parent = glass,
		}, {
			make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.55),
					NumberSequenceKeypoint.new(0.7, 0.95),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})

		-- rays (rare tiers) and the trophy, starting below the shelf
		local stand = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, trophyPx),
			Size = UDim2.fromOffset(trophyPx, trophyPx),
			BackgroundTransparency = 1,
			Parent = glass,
		})
		if tierInfo then
			local trophy = Trophy.build(r.tier, trophyPx)
			trophy.Parent = stand
		else
			Kit.text({
				Text = if r.answer then "✗" else "–",
				FontFace = F.display,
				TextSize = math.floor(trophyPx * 0.4),
				TextColor3 = if r.answer then T.bad else T.muted,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = stand,
			})
		end

		-- sliding glass door with a shine
		local door = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(150, 190, 230),
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = glass,
		}, {
			make("UIGradient", {
				Rotation = 35,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.6),
					NumberSequenceKeypoint.new(0.4, 0.6),
					NumberSequenceKeypoint.new(0.45, 0),
					NumberSequenceKeypoint.new(0.55, 0),
					NumberSequenceKeypoint.new(0.6, 0.6),
					NumberSequenceKeypoint.new(1, 0.6),
				}),
			}),
		})
		Kit.text({ Text = "?", FontFace = F.display, TextSize = 40, TextColor3 = T.text, TextTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = door })

		-- glass shelf with a light strip in the tier colour
		make("Frame", {
			Position = UDim2.new(0, -2, 0.62, -3),
			Size = UDim2.new(1, 4, 0, 6),
			BackgroundColor3 = if tierInfo then accent else Color3.fromRGB(70, 78, 96),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = slot,
		}, { Kit.corner(), Kit.gradient({ Color3.fromRGB(60, 60, 60), Color3.new(1, 1, 1), Color3.fromRGB(60, 60, 60) }, 0) })

		-- ribbon for the rare tiers
		if tierInfo and r.tier >= 5 then
			local ribbon = Kit.chip(if r.tier >= #Config.TIERS then "LEGENDARY" elseif r.tier >= #Config.TIERS - 1 then "EPIC" else "RARE", accent, true)
			ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
			ribbon.Position = UDim2.fromScale(0.5, 0)
			ribbon.ZIndex = 8
			ribbon.Parent = slot
		end

		-- rarity meter
		local meter = make("Frame", {
			Position = UDim2.new(0, 0, 0.62, 10),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundTransparency = 1,
			Parent = slot,
		}, { Kit.list(Enum.FillDirection.Horizontal, 3, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
		local pipCount = #Config.TIERS
		local pips: { Frame } = {}
		for i = 1, pipCount do
			pips[i] = make("Frame", {
				Size = UDim2.new(1 / pipCount, -3, 1, 0),
				BackgroundColor3 = Color3.fromRGB(40, 46, 62),
				BorderSizePixel = 0,
				LayoutOrder = i,
				Parent = meter,
			}, { Kit.corner() })
		end

		-- brass name plate
		local plate = make("Frame", {
			Position = UDim2.new(0, 0, 0.62, 22),
			Size = UDim2.new(1, 0, 0.38, -22),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Parent = slot,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 12) }),
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(30, 36, 50), Color3.fromRGB(18, 22, 32)) }),
			make("UIStroke", { Color = if tierInfo then accent else Color3.new(1, 1, 1), Transparency = if tierInfo then 0.5 else 0.88 }),
			Kit.pad(6, 8),
			Kit.list(Enum.FillDirection.Vertical, 1, { HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		})
		local function plateLine(textValue: string, font: Font, size: number, color: Color3, orderNo: number): TextLabel
			return Kit.text({
				Text = textValue,
				FontFace = font,
				TextSize = size,
				TextColor3 = color,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextWrapped = false,
				Size = UDim2.new(1, 0, 0, size + 2),
				LayoutOrder = orderNo,
				Parent = plate,
			})
		end
		plateLine(r.name, F.bodyBold, 12, T.muted, 1)
		plateLine(r.answer or "No answer", F.heading, 15, if r.correct then T.text elseif r.answer then T.bad else T.muted, 2)
		local tierLabel = plateLine(if tierInfo then string.upper(tierInfo.name) else (if r.answer then "NOT A FIT" else "TOO SLOW"), F.heading, 11, accent, 3)
		tierLabel.TextTransparency = 1
		local pointsLabel = plateLine("", F.display, 18, if tierInfo then T.lime else T.muted, 4)

		-- entrance
		local fade = make("UIScale", { Scale = 0.9, Parent = slot })
		Kit.tween(fade, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)

		-- the reveal, staggered per compartment
		task.delay(0.5 + (order - 1) * 0.65, function()
			if playToken ~= token then
				return
			end
			Kit.tween(door, 0.45, { Position = UDim2.fromScale(0, -1.05) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.25)
			Kit.tween(stand, 0.7, { Position = UDim2.new(0.5, 0, 1, -6) }, Enum.EasingStyle.Back)
			if isMe or not tierInfo then
				Kit.sound(if tierInfo then "good" else "bad")
			end
			-- fill the rarity meter up to the tier
			for i = 1, (if tierInfo then r.tier else 0) do
				if playToken ~= token then
					return
				end
				Kit.tween(pips[i], 0.12, { BackgroundColor3 = Config.TIERS[i].color })
				Kit.pop(pips[i], 1.6)
				task.wait(0.06)
			end
			tierLabel.TextTransparency = 0
			Kit.pop(tierLabel, 1.4)
			if tierInfo then
				countUp(pointsLabel, r.points, 0.4)
				if r.tier >= #Config.TIERS - 1 then
					onBigWin(r.tier)
				end
			else
				pointsLabel.Text = "+0"
			end
		end)
	end

	local function play(results: { Types.RevealRow }, prompt: string, examples: { string }, myUserId: number, onBigWin: (number) -> ())
		playToken += 1
		local token = playToken
		promptLabel.Text = prompt
		Kit.clear(shelves)

		-- Up to 5 compartments, always including yours.
		local shown: { Types.RevealRow } = {}
		local mine: Types.RevealRow? = nil
		for _, r in results do
			if r.userId == myUserId then
				mine = r
			end
		end
		for i = 1, math.min(MAX_SHOWN, #results) do
			shown[i] = results[i]
		end
		if mine and not table.find(shown, mine) then
			shown[#shown] = mine
		end

		local cabinetWidth = math.min(960, Responsive.width * 0.96) - 28
		local slotWidth = cabinetWidth / math.max(1, #shown) - 10
		local trophyPx = math.floor(math.clamp(math.min(slotWidth * 0.9, cabinetHeight * 0.55), 60, 190))

		for i, r in shown do
			compartment(i, #shown, r, r.userId == myUserId, trophyPx, token, onBigWin)
		end

		Kit.clear(alsoChips)
		alsoLabel.Visible = #examples > 0
		for i, name in examples do
			local c = Kit.chip(name, T.text)
			c.LayoutOrder = i
			c.Parent = alsoChips
		end
		Kit.show(root, true)
	end

	local function hide()
		playToken += 1
		Kit.show(root, false)
	end

	return { root = root, play = play, hide = hide, layout = layout }
end

return Cabinet
