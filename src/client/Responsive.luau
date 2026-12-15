--!strict
--[[
	Responsive: makes every screen fit phones, tablets and computers.

	The screens are laid out in "design pixels". On a small screen each
	screen root gets a UIScale below 1, and its size is grown by the same
	amount, so the layout sees a virtual canvas (Responsive.width x
	Responsive.height) that's never shorter than DESIGN_HEIGHT. Phones in
	landscape are about 375-430 points tall, so their canvas is ~560 design
	pixels tall and the screens switch to their `compact` layouts.

	Safe areas: notches, rounded corners and the iPhone home bar are kept
	clear with a UIPadding on each root (Responsive.insets). Full-screen
	backgrounds call Responsive.bleed so they still reach the edges.

	Roblox's own top bar (menu, chat) sits along the top. Responsive.topbar
	is its height and Responsive.topbarLeft where its buttons end, both in
	design pixels, so screens can put things beside it instead of under it.

	Only looks at the screen. No game logic.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Responsive = {}

-- The smallest canvas each kind of screen lays out on.
local PHONE_DESIGN = Vector2.new(1000, 560) -- short screens: phones in landscape
local DESIGN = Vector2.new(1100, 680) -- tablets and computers
local PHONE_HEIGHT = 500 -- safe-area height (real pixels / points) below which a screen counts as a phone
local MIN_SCALE = 0.5

-- Touch screen: phones, tablets and Studio's device emulator. Buttons get taller.
Responsive.touch = UserInputService.TouchEnabled

-- Smallest comfortable thing to press, in design pixels. Apple asks for
-- 44 points; at a phone's ~0.67 scale, 64 design pixels is about 43 points.
Responsive.TAP = if Responsive.touch then 64 else 44

Responsive.scale = 1
Responsive.width = 1280 -- virtual canvas size inside the safe area, in design pixels
Responsive.height = 720
Responsive.compact = false -- short screen (phones): screens use tighter layouts
Responsive.insets = { top = 0, left = 0, right = 0, bottom = 0 } -- safe-area insets, design pixels
Responsive.topbar = 58 -- height of Roblox's top bar row, design pixels
Responsive.topbarLeft = 0 -- where Roblox's top-left buttons end (inside the safe area), design pixels
Responsive.topbarRight = 0 -- room taken by Roblox buttons at the top right, design pixels
Responsive.keyboardTop = math.huge -- top of the on-screen keyboard in canvas design pixels (math.huge = hidden or unknown)

type Listener = () -> ()
local listeners: { Listener } = {}
local fullProbe: Frame? = nil
local safeProbe: Frame? = nil

local function fire()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

local function viewportSize(): Vector2
	local probe = fullProbe
	if probe and probe.AbsoluteSize.X > 0 then
		return probe.AbsoluteSize
	end
	return Workspace.CurrentCamera.ViewportSize
end

local function recompute()
	local full = viewportSize()
	if full.X <= 0 or full.Y <= 0 then
		return
	end

	-- device insets in real pixels: where the safe-area probe sits inside the full-screen one
	local left, top, right, bottom = 0, 0, 0, 0
	local fp, sp = fullProbe, safeProbe
	if fp and sp and sp.AbsoluteSize.X > 0 then
		local fpos, spos, ssize = fp.AbsolutePosition, sp.AbsolutePosition, sp.AbsoluteSize
		left = math.clamp(spos.X - fpos.X, 0, full.X * 0.2)
		top = math.clamp(spos.Y - fpos.Y, 0, full.Y * 0.2)
		right = math.clamp((fpos.X + full.X) - (spos.X + ssize.X), 0, full.X * 0.2)
		bottom = math.clamp((fpos.Y + full.Y) - (spos.Y + ssize.Y), 0, full.Y * 0.2)
	end
	local safe = Vector2.new(full.X - left - right, full.Y - top - bottom)

	local phone = safe.Y < PHONE_HEIGHT
	local design = if phone then PHONE_DESIGN else DESIGN
	local s = math.clamp(math.min(safe.Y / design.Y, safe.X / design.X), MIN_SCALE, 1)
	s = math.floor(s * 100 + 0.5) / 100

	-- Roblox's top bar: TopbarInset is the free part of that row, in screen pixels
	local barHeight, barLeft, barRight = 58, 0, 0
	local ok, inset = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(inset) == "Rect" and inset.Height > 0 then
		barHeight = inset.Max.Y
		barLeft = math.max(0, inset.Min.X - left)
		barRight = math.max(0, (full.X - right) - inset.Max.X)
	else
		barHeight = GuiService:GetGuiInset().Y
	end

	Responsive.scale = s
	Responsive.width = math.floor(safe.X / s)
	Responsive.height = math.floor(safe.Y / s)
	Responsive.compact = phone
	Responsive.insets = { top = top / s, left = left / s, right = right / s, bottom = bottom / s }
	Responsive.topbar = math.max(0, barHeight - top) / s
	Responsive.topbarLeft = barLeft / s
	Responsive.topbarRight = barRight / s
	fire()
end

local pending = false
local function schedule()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		recompute()
	end)
end

-- Call fn now and whenever the screen changes (rotation, window resize, keyboard).
function Responsive.watch(fn: Listener)
	table.insert(listeners, fn)
	fn()
end

-- Turn a full-screen root into a scaled, safe-area-padded canvas.
-- The root must sit at (0, 0) and fill its parent.
function Responsive.fit(root: GuiObject)
	local scale = root:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = root
	local pad = Instance.new("UIPadding")
	pad.Name = "SafeArea"
	pad.Parent = root
	Responsive.watch(function()
		local s = Responsive.scale
		root:SetAttribute("FitScale", s)
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		scale.Scale = s -- (Kit.show's fade-in animation also ends on FitScale)
		local i = Responsive.insets
		pad.PaddingTop = UDim.new(0, i.top)
		pad.PaddingLeft = UDim.new(0, i.left)
		pad.PaddingRight = UDim.new(0, i.right)
		pad.PaddingBottom = UDim.new(0, i.bottom)
	end)
end

-- A full-screen background inside a fitted root: reaches past the safe area to the edges.
function Responsive.bleed(frame: GuiObject)
	Responsive.watch(function()
		local i = Responsive.insets
		frame.Position = UDim2.fromOffset(-i.left, -i.top)
		frame.Size = UDim2.new(1, i.left + i.right, 1, i.top + i.bottom)
	end)
end

-- Pick a value for phones (compact) or bigger screens.
function Responsive.pick<V>(compactValue: V, normal: V): V
	return if Responsive.compact then compactValue else normal
end

-- A screen y position (e.g. a GuiObject's AbsolutePosition.Y) in a fitted root's canvas.
function Responsive.toCanvasY(screenY: number): number
	local origin = if fullProbe then fullProbe.AbsolutePosition.Y else 0
	return (screenY - origin) / Responsive.scale - Responsive.insets.top
end

-- Set up once, before building any screen. `gui` must have ScreenInsets = None.
function Responsive.init(gui: ScreenGui)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local probeGui = Instance.new("ScreenGui")
	probeGui.Name = "FillionSafeArea"
	probeGui.ResetOnSpawn = false
	probeGui.IgnoreGuiInset = true
	probeGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	probeGui.Enabled = true
	probeGui.DisplayOrder = -100
	local probe = Instance.new("Frame")
	probe.Name = "Safe"
	probe.Size = UDim2.fromScale(1, 1)
	probe.BackgroundTransparency = 1
	probe.Parent = probeGui
	probeGui.Parent = playerGui
	safeProbe = probe

	local full = Instance.new("Frame")
	full.Name = "FullScreenProbe"
	full.Size = UDim2.fromScale(1, 1)
	full.BackgroundTransparency = 1
	full.Parent = gui
	fullProbe = full

	for _, obj in { probe, full } do
		obj:GetPropertyChangedSignal("AbsoluteSize"):Connect(schedule)
		obj:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)
	end
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(schedule)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(schedule)
	end)

	-- on-screen keyboard (phones): where its top edge is, in the same design pixels
	local function keyboard()
		local top = math.huge
		if UserInputService.OnScreenKeyboardVisible then
			local y = UserInputService.OnScreenKeyboardPosition.Y
			if y > 0 then
				top = Responsive.toCanvasY(y)
			end
		end
		-- (no fire(): only the answer box cares, and it listens for the keyboard itself)
		Responsive.keyboardTop = top
	end
	UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(keyboard)
	UserInputService:GetPropertyChangedSignal("OnScreenKeyboardPosition"):Connect(keyboard)

	recompute()
end

return Responsive
