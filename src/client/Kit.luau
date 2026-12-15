--!strict
--[[
	Kit: the building blocks every screen uses. Colours, fonts, and small
	helpers for frames, text, buttons, avatars and animations.

	Restyle the whole game from the Theme table.
]]

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Kit = {}

Kit.Theme = {
	bg = Color3.fromRGB(8, 13, 24),
	panel = Color3.fromRGB(14, 22, 38),
	panel2 = Color3.fromRGB(22, 33, 54),
	line = Color3.fromRGB(46, 62, 92),
	lime = Color3.fromRGB(212, 255, 58),
	mint = Color3.fromRGB(110, 255, 196),
	text = Color3.fromRGB(244, 247, 252),
	muted = Color3.fromRGB(140, 158, 186),
	good = Color3.fromRGB(96, 230, 140),
	bad = Color3.fromRGB(255, 92, 102),
	warn = Color3.fromRGB(255, 188, 66),
	ink = Color3.fromRGB(8, 13, 24),
	gold = Color3.fromRGB(255, 205, 70),
}
local T = Kit.Theme

Kit.Fonts = {
	display = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy),
	heading = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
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

-- Rounded panel
function Kit.panel(props: { [string]: any }): Frame
	local p: { [string]: any } = {
		BackgroundColor3 = T.panel,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
	}
	for k, v in props do
		p[k] = v
	end
	return make("Frame", p, { Kit.corner(18), Kit.stroke(T.line, 1, 0.45) })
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

-- Fade a CanvasGroup in or out.
function Kit.show(group: CanvasGroup, visible: boolean)
	if visible then
		if not group.Visible then
			group.Visible = true
			group.GroupTransparency = 1
			Kit.scaleOf(group).Scale = 0.98
		end
		Kit.tween(group, 0.3, { GroupTransparency = 0 })
		Kit.tween(Kit.scaleOf(group), 0.3, { Scale = 1 })
	elseif group.Visible then
		local tw = Kit.tween(group, 0.2, { GroupTransparency = 1 })
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and group.GroupTransparency >= 0.99 then
				group.Visible = false
			end
		end)
	end
end

-- A button with hover and press feel.
function Kit.button(label: string, style: "primary" | "ghost" | "dark"): TextButton
	local bg = if style == "primary" then T.lime elseif style == "dark" then T.panel2 else T.panel
	local fg = if style == "primary" then T.ink else T.text
	local b = make("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = bg,
		BackgroundTransparency = if style == "ghost" then 0.4 else 0,
		Text = label,
		TextColor3 = fg,
		FontFace = F.heading,
		TextSize = 18,
		BorderSizePixel = 0,
	}, {
		Kit.corner(14),
		if style ~= "primary" then Kit.stroke(T.line, 1, 0.2) else Kit.stroke(T.lime, 0, 1),
	})
	local scale = Kit.scaleOf(b)
	b.MouseEnter:Connect(function()
		Kit.tween(scale, 0.15, { Scale = 1.03 })
	end)
	b.MouseLeave:Connect(function()
		Kit.tween(scale, 0.15, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		Kit.tween(scale, 0.08, { Scale = 0.96 })
	end)
	b.MouseButton1Up:Connect(function()
		Kit.tween(scale, 0.15, { Scale = 1.03 }, Enum.EasingStyle.Back)
	end)
	return b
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
		BackgroundTransparency = if filled then 0 else 0.85,
		AutomaticSize = Enum.AutomaticSize.XY,
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	Kit.corner().Parent = chip
	Kit.pad(5, 12).Parent = chip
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

return Kit
