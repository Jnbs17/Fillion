--!strict
--[[
	Kit: the building blocks every screen uses. Colours, fonts, and small
	helpers for frames, text, buttons, avatars and animations.

	Restyle the whole game from the Theme table.
]]

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Responsive = require(script.Parent.Responsive)

local Kit = {}

Kit.Theme = {
	bg = Color3.fromRGB(6, 8, 14),
	glass = Color3.fromRGB(18, 22, 32), -- frosted panels (drawn semi-transparent over a blurred world)
	panel = Color3.fromRGB(18, 22, 32),
	panel2 = Color3.fromRGB(30, 36, 50),
	line = Color3.fromRGB(255, 255, 255), -- hairline borders, used very transparent
	edge = Color3.fromRGB(58, 66, 86), -- solid dim borders and inactive bits
	lime = Color3.fromRGB(200, 255, 46),
	mint = Color3.fromRGB(64, 240, 190),
	violet = Color3.fromRGB(132, 102, 255),
	text = Color3.fromRGB(246, 248, 252),
	muted = Color3.fromRGB(150, 160, 182),
	good = Color3.fromRGB(61, 220, 151),
	bad = Color3.fromRGB(255, 92, 122),
	warn = Color3.fromRGB(255, 186, 60),
	ink = Color3.fromRGB(6, 8, 14),
	gold = Color3.fromRGB(255, 205, 70),
}
local T = Kit.Theme

Kit.Fonts = {
	display = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	heading = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	bodyBold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
}
local F = Kit.Fonts

-- make("Frame", { Size = ... }, { children })
function Kit.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local make = Kit.make

function Kit.corner(px: number?): UICorner
	return make("UICorner", { CornerRadius = if px then UDim.new(0, px) else UDim.new(1, 0) })
end

function Kit.stroke(color: Color3, thickness: number?, transparency: number?): UIStroke
	return make("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Kit.pad(top: number, right: number?, bottom: number?, left: number?): UIPadding
	return make("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right or top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, left or right or top),
	})
end

function Kit.list(direction: Enum.FillDirection, gap: number, props: { [string]: any }?): UIListLayout
	local l = make("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

function Kit.gradient(colors: { Color3 }, rotation: number?): UIGradient
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), c))
	end
	return make("UIGradient", { Color = ColorSequence.new(keys), Rotation = rotation or 0 })
end

-- Text with sensible defaults. `size` is the font size in pixels.
function Kit.text(props: { [string]: any }): TextLabel
	local p: { [string]: any } = {
		BackgroundTransparency = 1,
		TextColor3 = T.text,
		FontFace = F.body,
		TextSize = 18,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = false,
	}
	for k, v in props do
		p[k] = v
	end
	return make("TextLabel", p)
end

-- Frosted-glass panel: dark tint, hairline border, light catching the top edge.
function Kit.panel(props: { [string]: any }): Frame
	local p: { [string]: any } = {
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.22,
		BorderSizePixel = 0,
	}
	for k, v in props do
		p[k] = v
	end
	return make("Frame", p, {
		Kit.corner(24),
		Kit.stroke(T.line, 1, 0.88),
		Kit.sheen(),
	})
end

-- A soft top-to-bottom sheen that makes a flat panel read as glass.
function Kit.sheen(): UIGradient
	return make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 175, 190)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0.15),
		}),
	})
end

-- Soft drop shadow: a few stacked, blurred-looking layers behind `target`.
-- Put it in the same parent as the target, one ZIndex below.
function Kit.shadow(target: GuiObject, radius: number?): Frame
	local holder = make("Frame", {
		Name = target.Name .. "Shadow",
		AnchorPoint = target.AnchorPoint,
		Position = target.Position + UDim2.fromOffset(0, 10),
		Size = target.Size,
		AutomaticSize = target.AutomaticSize,
		BackgroundTransparency = 1,
		ZIndex = target.ZIndex - 1,
	})
	for i, grow in { 4, 12, 24 } do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, grow, 1, grow),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.72 + i * 0.08,
			BorderSizePixel = 0,
			ZIndex = target.ZIndex - 1,
			Parent = holder,
		}, { Kit.corner((radius or 24) + grow / 2) })
	end
	return holder
end

-- Blur the 3D world behind the UI (only on this player's screen).
local Lighting = game:GetService("Lighting")
local blur = make("BlurEffect", { Name = "FillionBlur", Size = 0, Parent = Lighting })
function Kit.setBlur(size: number)
	Kit.tween(blur, 0.6, { Size = size })
end

-- Tween helper
function Kit.tween(inst: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

function Kit.scaleOf(inst: GuiObject): UIScale
	local s = inst:FindFirstChildOfClass("UIScale")
	if s then
		return s
	end
	return make("UIScale", { Parent = inst })
end

-- Quick "pop" when something appears or changes.
function Kit.pop(inst: GuiObject, from: number?)
	local s = Kit.scaleOf(inst)
	s.Scale = from or 0.9
	Kit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Side-to-side shake, for a rejected answer.
function Kit.shake(inst: GuiObject)
	local start = inst.Position
	task.spawn(function()
		for _, dx in { -10, 9, -7, 5, -3, 0 } do
			inst.Position = start + UDim2.fromOffset(dx, 0)
			task.wait(0.035)
		end
		inst.Position = start
	end)
end

-- Fade a CanvasGroup in or out. (A screen fitted by Responsive keeps its fit scale.)
function Kit.show(group: CanvasGroup, visible: boolean)
	if visible then
		local base = group:GetAttribute("FitScale")
		local target = if typeof(base) == "number" then base else 1
		if not group.Visible then
			group.Visible = true
			group.GroupTransparency = 1
			Kit.scaleOf(group).Scale = target * 0.98
		end
		Kit.tween(group, 0.3, { GroupTransparency = 0 })
		Kit.tween(Kit.scaleOf(group), 0.3, { Scale = target })
	elseif group.Visible then
		local tw = Kit.tween(group, 0.2, { GroupTransparency = 1 })
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and group.GroupTransparency >= 0.99 then
				group.Visible = false
			end
		end)
	end
end

-- A pill button with hover glow and press feel.
function Kit.button(label: string, style: "primary" | "ghost" | "dark"): TextButton
	local primary = style == "primary"
	local b = make("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = if primary then Color3.new(1, 1, 1) else T.glass,
		BackgroundTransparency = if primary then 0 elseif style == "ghost" then 0.45 else 0.15,
		Text = label,
		TextColor3 = if primary then T.ink else T.text,
		FontFace = F.heading,
		TextSize = 18,
		BorderSizePixel = 0,
	}, {
		Kit.corner(),
	})
	if primary then
		Kit.gradient({ T.lime, T.mint }, 0).Parent = b
	end
	local stroke = Kit.stroke(if primary then T.lime else T.line, if primary then 2 else 1, if primary then 1 else 0.85)
	stroke.Parent = b
	local scale = Kit.scaleOf(b)
	if Responsive.touch then
		-- touch screens have no hover, and a tap never "leaves": just press and release
		b.MouseButton1Down:Connect(function()
			Kit.tween(scale, 0.08, { Scale = 0.95 })
		end)
		local function release()
			Kit.tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		b.MouseButton1Up:Connect(release)
		b.MouseLeave:Connect(release)
		b.Activated:Connect(release)
		return b
	end
	b.MouseEnter:Connect(function()
		Kit.tween(scale, 0.18, { Scale = 1.03 })
		Kit.tween(stroke, 0.18, { Transparency = if primary then 0.4 else 0.5 })
	end)
	b.MouseLeave:Connect(function()
		Kit.tween(scale, 0.18, { Scale = 1 })
		Kit.tween(stroke, 0.18, { Transparency = if primary then 1 else 0.85 })
	end)
	b.MouseButton1Down:Connect(function()
		Kit.tween(scale, 0.08, { Scale = 0.96 })
	end)
	b.MouseButton1Up:Connect(function()
		Kit.tween(scale, 0.18, { Scale = 1.03 }, Enum.EasingStyle.Back)
	end)
	return b
end

-- Slowly sweep a gradient across text or a frame (for titles and highlights).
function Kit.shimmer(gradient: UIGradient, seconds: number?)
	gradient.Offset = Vector2.new(-1, 0)
	TweenService:Create(
		gradient,
		TweenInfo.new(seconds or 3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Offset = Vector2.new(1, 0) }
	):Play()
end

-- Round avatar headshot with the player's initial underneath (shown if the picture can't load,
-- for example the test players in Studio).
function Kit.avatar(userId: number, name: string, size: number, ring: Color3?): Frame
	local holder = make("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = T.panel2,
		BorderSizePixel = 0,
	}, {
		Kit.corner(),
		Kit.text({
			Text = string.upper(string.sub(name, 1, 1)),
			FontFace = F.heading,
			TextSize = math.floor(size * 0.45),
			TextColor3 = T.muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
		}),
	})
	if userId > 0 then
		make("ImageLabel", {
			Name = "Picture",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`,
			Parent = holder,
		}, { Kit.corner() })
	end
	if ring then
		Kit.stroke(ring, 3).Parent = holder
	end
	return holder
end

-- Pill-shaped tag, e.g. "CLUBS" or "+50 UNIQUE".
function Kit.chip(label: string, color: Color3, filled: boolean?): TextLabel
	local chip = Kit.text({
		Text = label,
		FontFace = F.heading,
		TextSize = 13,
		TextColor3 = if filled then T.ink else color,
		BackgroundColor3 = color,
		BackgroundTransparency = if filled then 0 else 0.86,
		AutomaticSize = Enum.AutomaticSize.XY,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.corner().Parent = chip
	Kit.stroke(color, 1, if filled then 1 else 0.6).Parent = chip
	Kit.pad(6, 12).Parent = chip
	return chip
end

function Kit.clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- Sounds: one built-in sample at different pitches, so there's nothing to upload.
local ping = make("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Parent = SoundService })
function Kit.sound(kind: "lock" | "tick" | "good" | "bad" | "go" | "win")
	local speed = ({ lock = 1.2, tick = 0.8, good = 1.5, bad = 0.6, go = 1, win = 1.8 })[kind] or 1
	local s = ping:Clone()
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

-- Referee's whistle. Uses Config.WHISTLE_SOUND_ID if set; otherwise a quick
-- high trill made from the built-in ping, so there's nothing to upload or license.
function Kit.whistle()
	if Config.WHISTLE_SOUND_ID ~= "" then
		local s = make("Sound", { SoundId = Config.WHISTLE_SOUND_ID, Volume = 0.6, Parent = SoundService })
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		return
	end
	task.spawn(function()
		-- One sharp, long referee blast: a fast warble (like the pea rattling
		-- inside a real whistle) that rises a touch, holds, then cuts off.
		local start = os.clock()
		local length = 0.75
		local high = false
		while os.clock() - start < length do
			local t = (os.clock() - start) / length
			local base = 3.0 + math.min(t * 4, 1) * 0.25 -- quick rise, then hold
			local s = ping:Clone()
			s.PlaybackSpeed = base + (if high then 0.18 else 0)
			s.Volume = if t < 0.1 then 0.25 + t * 2.5 else 0.5
			s.Parent = SoundService
			s:Play()
			s.Ended:Once(function()
				s:Destroy()
			end)
			high = not high
			task.wait(0.03)
		end
	end)
end

-- Purchase fanfare: a coin "cha-ching", a rising run, a big chord and a
-- sparkle tail. Uses Config.PURCHASE_SOUND_ID if set; otherwise it's built from
-- the same built-in ping, so there's nothing to upload or license.
function Kit.purchase()
	if Config.PURCHASE_SOUND_ID ~= "" then
		local s = make("Sound", { SoundId = Config.PURCHASE_SOUND_ID, Volume = 0.7, Parent = SoundService })
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		return
	end
	local function note(speed: number, volume: number)
		local s = ping:Clone()
		s.PlaybackSpeed = speed
		s.Volume = volume
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
	task.spawn(function()
		-- cha-ching: two bright coin clinks
		note(2.6, 0.45)
		task.wait(0.06)
		note(3.3, 0.5)
		task.wait(0.14)
		-- rising run (a major arpeggio)
		for _, speed in { 1.0, 1.26, 1.5, 2.0 } do
			note(speed, 0.45)
			task.wait(0.085)
		end
		-- the big chord, all at once
		note(2.0, 0.6)
		note(2.52, 0.5)
		note(3.0, 0.5)
		task.wait(0.12)
		-- sparkle tail, fading out
		for i = 1, 6 do
			note(3.4 + math.random() * 0.8, 0.3 - i * 0.04)
			task.wait(0.05)
		end
	end)
end

return Kit
