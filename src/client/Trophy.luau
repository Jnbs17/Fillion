--!strict
--[[
	Trophy: draws the seven trophies from plain UI frames (no images to upload).

	Original designs that get grander with every tier:

	  1 County Cup        small cup on a wooden block
	  2 Regional Shield        + handles, two-step base
	  3 Second Tier      + lid and a band of gems, black base with metal trim
	  4 Top Flight    + crown, marble steps, soft glow
	  5 Continental Shield     + big handles, light rays, sparkles, gold plaque
	  6 Continental Cup  + huge handles, laurel wreath, brighter rays
	  7 World Crown         solid gold with orb and star, gold laurels,
	                      double rays, light beams, pulsing halo

	Colours come from Config.TIERS. Trophy.build(tier, size) returns a Frame
	`size` pixels square with the trophy standing on its bottom edge.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)
local make = Kit.make

local Trophy = {}

type Shape = {
	scale: number, -- overall size (rarer = bigger)
	bowlW: number,
	bowlH: number,
	stemH: number,
	handle: number, -- handle ring size (0 = none)
	lid: boolean,
	gems: boolean,
	crown: boolean,
	tall: boolean, -- tapered body with orb and star (top tier)
	steps: number, -- plinth steps
	plinth: Color3,
	halo: number, -- 0 = none, else glow size
	rays: number, -- 0 = none, 1 = one set, 2 = two counter-rotating sets
	sparkles: number,
	laurel: boolean,
	beams: boolean,
}

local WOOD = Color3.fromRGB(70, 46, 30)
local BLACK = Color3.fromRGB(20, 22, 28)
local MARBLE = Color3.fromRGB(230, 232, 238)
local GOLD = Color3.fromRGB(255, 205, 70)
local GREEN = Color3.fromRGB(32, 150, 90)

local SHAPES: { Shape } = {
	{ scale = 0.58, bowlW = 0.42, bowlH = 0.30, stemH = 0.10, handle = 0, lid = false, gems = false, crown = false, tall = false, steps = 1, plinth = WOOD, halo = 0, rays = 0, sparkles = 0, laurel = false, beams = false },
	{ scale = 0.66, bowlW = 0.44, bowlH = 0.32, stemH = 0.12, handle = 0.15, lid = false, gems = false, crown = false, tall = false, steps = 2, plinth = WOOD, halo = 0, rays = 0, sparkles = 0, laurel = false, beams = false },
	{ scale = 0.74, bowlW = 0.44, bowlH = 0.36, stemH = 0.13, handle = 0.16, lid = true, gems = true, crown = false, tall = false, steps = 2, plinth = BLACK, halo = 0, rays = 0, sparkles = 0, laurel = false, beams = false },
	{ scale = 0.82, bowlW = 0.42, bowlH = 0.40, stemH = 0.14, handle = 0.16, lid = true, gems = true, crown = true, tall = false, steps = 3, plinth = MARBLE, halo = 0.9, rays = 0, sparkles = 2, laurel = false, beams = false },
	{ scale = 0.90, bowlW = 0.50, bowlH = 0.38, stemH = 0.14, handle = 0.26, lid = false, gems = true, crown = false, tall = false, steps = 3, plinth = BLACK, halo = 1.1, rays = 1, sparkles = 4, laurel = false, beams = false },
	{ scale = 0.98, bowlW = 0.46, bowlH = 0.44, stemH = 0.15, handle = 0.34, lid = false, gems = true, crown = false, tall = false, steps = 3, plinth = BLACK, halo = 1.25, rays = 1, sparkles = 7, laurel = true, beams = false },
	{ scale = 1.06, bowlW = 0.34, bowlH = 0.52, stemH = 0.06, handle = 0, lid = false, gems = false, crown = false, tall = true, steps = 3, plinth = GREEN, halo = 1.45, rays = 2, sparkles = 12, laurel = true, beams = true },
}
Trophy.SHAPES = SHAPES
Trophy.TOP_TIER = #SHAPES

-- Metallic shine: dark edge, base colour, bright streak, base colour, dark edge.
local function metal(color: Color3, rotation: number?): UIGradient
	local h, s, v = color:ToHSV()
	local light = Color3.fromHSV(h, s * 0.35, math.min(1, v + 0.4))
	local dark = Color3.fromHSV(h, math.min(1, s * 1.1), v * 0.5)
	return make("UIGradient", {
		Rotation = rotation or 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, dark),
			ColorSequenceKeypoint.new(0.28, color),
			ColorSequenceKeypoint.new(0.42, light),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.58, color),
			ColorSequenceKeypoint.new(1, dark),
		}),
	})
end

local function piece(parent: Instance, color: Color3, pos: UDim2, size: UDim2, radius: UDim?, square: boolean?): Frame
	local f = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = pos,
		Size = size,
		SizeConstraint = if square then Enum.SizeConstraint.RelativeXX else Enum.SizeConstraint.RelativeXY,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Parent = parent,
	})
	metal(color).Parent = f
	if radius then
		make("UICorner", { CornerRadius = radius, Parent = f })
	end
	return f
end

local function ring(parent: Instance, color: Color3, centre: UDim2, size: number, thickness: number)
	local r = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = centre,
		Size = UDim2.fromScale(size, size),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundTransparency = 1,
		Parent = parent,
	}, { Kit.corner() })
	local s = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = thickness, Parent = r })
	metal(color, 90).Parent = s
end

local function loop(inst: Instance, seconds: number, goal: { [string]: any }, reverses: boolean, delay: number?)
	TweenService:Create(inst, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, reverses, delay or 0), goal):Play()
end

-- Soft glow: stacked circles, faint at the edge, gently pulsing.
local function halo(parent: Instance, color: Color3, size: number)
	local h = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	for i = 1, 5 do
		local f = 1 - (i - 1) * 0.17
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(f, f),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.93 - i * 0.025,
			BorderSizePixel = 0,
			Parent = h,
		}, { Kit.corner() })
	end
	local scale = make("UIScale", { Parent = h })
	loop(scale, 1.6, { Scale = 1.08 }, true)
end

-- Spinning light rays behind a trophy.
function Trophy.rays(color: Color3, sizePx: number, count: number?, reverse: boolean?): Frame
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
	})
	local n = count or 6
	for i = 0, n - 1 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, math.max(4, math.floor(sizePx * 0.07)), 1, 0),
			Rotation = i * (180 / n),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.7,
			BorderSizePixel = 0,
			Parent = holder,
		}, {
			make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	TweenService:Create(
		holder,
		TweenInfo.new(if reverse then 14 else 9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1),
		{ Rotation = if reverse then -360 else 360 }
	):Play()
	return holder
end

local function sparkles(parent: Instance, count: number, color: Color3)
	local rng = Random.new(count * 31)
	for i = 1, count do
		local star = Kit.text({
			Text = "✦",
			TextScaled = true,
			TextColor3 = if i % 3 == 0 then Color3.new(1, 1, 1) else color,
			TextTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(rng:NextNumber(0.08, 0.92), rng:NextNumber(0.05, 0.75)),
			Size = UDim2.fromScale(rng:NextNumber(0.05, 0.1), rng:NextNumber(0.05, 0.1)),
			Rotation = rng:NextInteger(0, 45),
			Parent = parent,
		})
		loop(star, rng:NextNumber(0.7, 1.3), { TextTransparency = 0, Rotation = star.Rotation + 45 }, true, rng:NextNumber(0, 1.2))
	end
end

-- Laurel wreath cradling the trophy: leaves along a U-shaped arc.
local function laurel(parent: Instance, color: Color3)
	local cx, cy, r = 0.5, 0.52, 0.43
	for _, side in { -1, 1 } do
		for i = 0, 8 do
			local deg = -35 + i * 13 -- from the upper side down towards the bottom
			local a = math.rad(deg)
			local leaf = make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(cx + side * r * math.cos(a), cy + r * math.sin(a)),
				Size = UDim2.fromScale(0.1, 0.045),
				Rotation = side * (deg + 90) + side * 25,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Parent = parent,
			}, { Kit.corner() })
			metal(color, 90).Parent = leaf
		end
	end
end

-- Light beams rising from the base.
local function beams(parent: Instance, color: Color3)
	for i, deg in { -14, 0, 14 } do
		local beam = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.92),
			Size = UDim2.fromScale(0.12, 1.1),
			Rotation = deg,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Parent = parent,
		}, {
			make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.7, 0.4),
					NumberSequenceKeypoint.new(1, 0.9),
				}),
			}),
		})
		loop(beam, 1.4 + i * 0.3, { BackgroundTransparency = 0.8 }, true)
	end
end

function Trophy.build(tier: number, sizePx: number): Frame
	local index = math.clamp(tier, 1, #SHAPES)
	local shape = SHAPES[index]
	local color = Config.TIERS[math.clamp(tier, 1, #Config.TIERS)].color
	local trim = if index >= 5 then GOLD else color

	local holder = make("Frame", {
		Name = "Trophy",
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
	})

	-- effects behind the trophy
	if shape.halo > 0 then
		halo(holder, color, shape.halo)
	end
	if shape.rays > 0 then
		local rays = Trophy.rays(color, math.floor(sizePx * 1.4), 6)
		rays.Position = UDim2.fromScale(0.5, 0.45)
		rays.Parent = holder
		if shape.rays > 1 then
			local rays2 = Trophy.rays(Color3.new(1, 1, 1), math.floor(sizePx * 1.1), 4, true)
			rays2.Position = UDim2.fromScale(0.5, 0.45)
			rays2.Parent = holder
		end
	end
	if shape.beams then
		beams(holder, color)
	end

	-- the trophy itself, scaled by tier and standing on the bottom edge
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(shape.scale, shape.scale),
		BackgroundTransparency = 1,
		Parent = holder,
	})
	local thick = math.max(2, math.floor(sizePx * shape.scale * 0.035))

	if shape.laurel then
		laurel(box, if index >= 7 then GOLD else Color3.fromRGB(200, 210, 225))
	end

	-- stepped plinth (widest step at the bottom)
	local y = 1
	for step = 1, shape.steps do
		local w = 0.56 - (step - 1) * 0.08
		local h = if step == 1 then 0.08 else 0.05
		local block = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(w, h),
			BackgroundColor3 = shape.plinth,
			BorderSizePixel = 0,
			Parent = box,
		}, { make("UICorner", { CornerRadius = UDim.new(0.2, 0) }) })
		if shape.plinth == MARBLE then
			make("UIGradient", { Rotation = 25, Color = ColorSequence.new(MARBLE, Color3.fromRGB(180, 186, 200)), Parent = block })
		end
		if shape.steps > 1 then
			piece(block, trim, UDim2.fromScale(0.5, 0.22), UDim2.fromScale(1, 0.14)) -- metal trim
		end
		y -= h
	end
	if index >= 5 then
		piece(box, GOLD, UDim2.fromScale(0.5, 0.985), UDim2.fromScale(0.22, 0.045), UDim.new(0.2, 0)) -- plaque
	end

	-- foot, stem and collar
	piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(0.3, 0.04), UDim.new(0.3, 0))
	y -= 0.04
	piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(0.09, shape.stemH))
	y -= shape.stemH
	piece(box, color, UDim2.fromScale(0.5, y + 0.012), UDim2.fromScale(0.2, 0.035), UDim.new(0.5, 0))

	local bowlTop = y - shape.bowlH
	if shape.tall then
		-- tapered body rising to an orb, with a star on top
		piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(shape.bowlW * 0.5, shape.bowlH * 0.5), UDim.new(0.25, 0))
		piece(box, color, UDim2.fromScale(0.5, y - shape.bowlH * 0.35), UDim2.fromScale(shape.bowlW * 0.8, shape.bowlH * 0.45), UDim.new(0.45, 0))
		piece(box, color, UDim2.fromScale(0.5, y - shape.bowlH * 0.62), UDim2.fromScale(shape.bowlW, shape.bowlH * 0.25), UDim.new(0.5, 0))
		local orb = piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.04), UDim2.fromScale(0.3, 0.3), UDim.new(1, 0), true)
		for i = 1, 2 do
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.33 * i),
				Size = UDim2.fromScale(0.9, 0.05),
				BackgroundColor3 = Color3.fromRGB(150, 100, 20),
				BackgroundTransparency = 0.4,
				BorderSizePixel = 0,
				Parent = orb,
			})
		end
		local star = Kit.text({
			Text = "★",
			TextScaled = true,
			TextColor3 = Color3.fromRGB(255, 236, 160),
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, bowlTop - 0.2),
			Size = UDim2.fromScale(0.22, 0.17),
			Parent = box,
		})
		loop(star, 1.2, { TextColor3 = Color3.new(1, 1, 1) }, true)
	else
		local bowl = piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(shape.bowlW, shape.bowlH), UDim.new(0.5, 0))
		piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.035), UDim2.fromScale(shape.bowlW * 1.1, 0.05), UDim.new(0.5, 0)) -- rim
		for i = 1, (if index >= 4 then 2 else 1) do
			make("Frame", { -- engraved band
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.36 + (i - 1) * 0.14),
				Size = UDim2.fromScale(1, 0.06),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.55,
				BorderSizePixel = 0,
				Parent = bowl,
			})
		end
		if shape.gems then
			local gemColors = { Color3.fromRGB(255, 70, 110), Color3.fromRGB(80, 200, 255), Color3.fromRGB(110, 255, 150) }
			for i = -1, 1 do
				make("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5 + i * 0.24, 0.43),
					Size = UDim2.fromScale(0.13, 0.13),
					SizeConstraint = Enum.SizeConstraint.RelativeXX,
					Rotation = 45,
					BackgroundColor3 = gemColors[i + 2],
					BorderSizePixel = 0,
					Parent = bowl,
				}, { make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.4, Thickness = 1 }) })
			end
		end
		if shape.handle > 0 then
			local hy = bowlTop + shape.bowlH * 0.42
			local hx = shape.bowlW / 2
			ring(box, color, UDim2.fromScale(0.5 - hx, hy), shape.handle, thick)
			ring(box, color, UDim2.fromScale(0.5 + hx, hy), shape.handle, thick)
		end
		if shape.lid then
			piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.01), UDim2.fromScale(shape.bowlW * 0.7, 0.06), UDim.new(0.5, 0))
			piece(box, color, UDim2.fromScale(0.5, bowlTop - 0.045), UDim2.fromScale(0.07, 0.07), UDim.new(1, 0), true)
		end
		if shape.crown then
			for i = -2, 2 do
				local spike = piece(box, GOLD, UDim2.fromScale(0.5 + i * 0.055, bowlTop - 0.07 + math.abs(i) * 0.015), UDim2.fromScale(0.05, 0.05), nil, true)
				spike.Rotation = 45
			end
		end
	end

	if shape.sparkles > 0 then
		sparkles(holder, shape.sparkles, if index >= 7 then GOLD else color)
	end
	return holder
end

return Trophy
