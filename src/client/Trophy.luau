--!strict
--[[
	Trophy: draws the seven trophies from plain UI frames (no images to upload).

	These are original, generic cup designs: each tier just gets bigger,
	shinier and fancier. Colours come from Config.TIERS.

	Trophy.build(tier, size) returns a Frame `size` pixels square, with the
	trophy standing on the bottom edge.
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
	crown: boolean,
	star: boolean,
	tall: boolean, -- tapered "tall" cup instead of a round bowl
	plinth: Color3,
}

local DARK_WOOD = Color3.fromRGB(46, 32, 22)
local BLACK = Color3.fromRGB(22, 24, 30)

local SHAPES: { Shape } = {
	{ scale = 0.62, bowlW = 0.42, bowlH = 0.30, stemH = 0.10, handle = 0, lid = false, crown = false, star = false, tall = false, plinth = DARK_WOOD },
	{ scale = 0.70, bowlW = 0.44, bowlH = 0.32, stemH = 0.12, handle = 0.15, lid = false, crown = false, star = false, tall = false, plinth = DARK_WOOD },
	{ scale = 0.78, bowlW = 0.44, bowlH = 0.36, stemH = 0.13, handle = 0.16, lid = true, crown = false, star = false, tall = false, plinth = BLACK },
	{ scale = 0.86, bowlW = 0.40, bowlH = 0.40, stemH = 0.14, handle = 0.14, lid = true, crown = true, star = false, tall = false, plinth = BLACK },
	{ scale = 0.92, bowlW = 0.50, bowlH = 0.38, stemH = 0.14, handle = 0.24, lid = false, crown = false, star = false, tall = false, plinth = BLACK },
	{ scale = 0.98, bowlW = 0.46, bowlH = 0.42, stemH = 0.15, handle = 0.32, lid = false, crown = false, star = false, tall = false, plinth = BLACK },
	{ scale = 1.04, bowlW = 0.32, bowlH = 0.50, stemH = 0.08, handle = 0, lid = false, crown = false, star = true, tall = true, plinth = Color3.fromRGB(30, 90, 60) },
}

-- Metallic shine: light edge, base colour, dark edge.
local function metal(color: Color3, rotation: number?): UIGradient
	local h, s, v = color:ToHSV()
	local light = Color3.fromHSV(h, s * 0.45, math.min(1, v + 0.35))
	local dark = Color3.fromHSV(h, math.min(1, s * 1.1), v * 0.55)
	return make("UIGradient", {
		Rotation = rotation or 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, dark),
			ColorSequenceKeypoint.new(0.3, color),
			ColorSequenceKeypoint.new(0.45, light),
			ColorSequenceKeypoint.new(0.6, color),
			ColorSequenceKeypoint.new(1, dark),
		}),
	})
end

local function piece(parent: Instance, color: Color3, pos: UDim2, size: UDim2, radius: UDim?): Frame
	local f = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = pos,
		Size = size,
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

local function ring(parent: Instance, color: Color3, centre: UDim2, size: number, thickness: number): Frame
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
	return r
end

function Trophy.build(tier: number, sizePx: number): Frame
	local shape = SHAPES[math.clamp(tier, 1, #SHAPES)]
	local color = Config.TIERS[math.clamp(tier, 1, #Config.TIERS)].color
	local holder = make("Frame", {
		Name = "Trophy",
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
	})
	-- inner box scaled by tier, standing on the bottom edge
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(shape.scale, shape.scale),
		BackgroundTransparency = 1,
		Parent = holder,
	})
	local thick = math.max(2, math.floor(sizePx * shape.scale * 0.035))

	-- plinth
	local plinthH = 0.13
	local plinth = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromScale(0.5, plinthH),
		BackgroundColor3 = shape.plinth,
		BorderSizePixel = 0,
		Parent = box,
	}, { make("UICorner", { CornerRadius = UDim.new(0.15, 0) }) })
	piece(plinth, color, UDim2.fromScale(0.5, 0.62), UDim2.fromScale(1, 0.18))

	-- foot + stem
	local y = 1 - plinthH
	piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(0.3, 0.04), UDim.new(0.3, 0))
	y -= 0.04
	piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(0.09, shape.stemH))
	y -= shape.stemH
	piece(box, color, UDim2.fromScale(0.5, y + 0.01), UDim2.fromScale(0.18, 0.035), UDim.new(0.5, 0))

	-- bowl
	local bowlTop = y - shape.bowlH
	if shape.tall then
		-- tall tapered body: narrow bottom, wide top, sphere and star on top
		piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(shape.bowlW * 0.55, shape.bowlH * 0.55), UDim.new(0.2, 0))
		piece(box, color, UDim2.fromScale(0.5, y - shape.bowlH * 0.45), UDim2.fromScale(shape.bowlW, shape.bowlH * 0.6), UDim.new(0.45, 0))
		local orb = piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.02), UDim2.fromScale(0.26, 0.26), UDim.new(1, 0))
		orb.SizeConstraint = Enum.SizeConstraint.RelativeXX
		-- green bands on the base
		make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.35), Size = UDim2.fromScale(1, 0.12), BackgroundColor3 = Color3.fromRGB(40, 160, 90), BorderSizePixel = 0, Parent = plinth })
	else
		local bowl = piece(box, color, UDim2.fromScale(0.5, y), UDim2.fromScale(shape.bowlW, shape.bowlH), UDim.new(0.5, 0))
		-- flat rim on top of the bowl
		piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.035), UDim2.fromScale(shape.bowlW * 1.08, 0.05), UDim.new(0.5, 0))
		-- a band across the bowl
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(1, 0.08),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Parent = bowl,
		})
		if shape.handle > 0 then
			local hy = bowlTop + shape.bowlH * 0.42
			local hx = shape.bowlW / 2
			ring(box, color, UDim2.fromScale(0.5 - hx, hy), shape.handle, thick)
			ring(box, color, UDim2.fromScale(0.5 + hx, hy), shape.handle, thick)
		end
		if shape.lid then
			piece(box, color, UDim2.fromScale(0.5, bowlTop + 0.01), UDim2.fromScale(shape.bowlW * 0.7, 0.06), UDim.new(0.5, 0))
			local knob = piece(box, color, UDim2.fromScale(0.5, bowlTop - 0.04), UDim2.fromScale(0.07, 0.07), UDim.new(1, 0))
			knob.SizeConstraint = Enum.SizeConstraint.RelativeXX
		end
		if shape.crown then
			for i = -1, 1 do
				local spike = piece(box, color, UDim2.fromScale(0.5 + i * 0.07, bowlTop - 0.08), UDim2.fromScale(0.06, 0.06))
				spike.SizeConstraint = Enum.SizeConstraint.RelativeXX
				spike.Rotation = 45
			end
		end
	end
	if shape.star then
		Kit.text({
			Text = "★",
			TextScaled = true,
			TextColor3 = Color3.fromRGB(255, 240, 180),
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, bowlTop - 0.1),
			Size = UDim2.fromScale(0.22, 0.16),
			Parent = box,
		})
	end
	return holder
end

-- Spinning light rays behind a trophy, for the rare tiers.
function Trophy.rays(color: Color3, sizePx: number): Frame
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(sizePx, sizePx),
		BackgroundTransparency = 1,
	})
	for i = 0, 5 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, math.floor(sizePx * 0.08), 1, 0),
			Rotation = i * 30,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.75,
			BorderSizePixel = 0,
			Parent = holder,
		}, {
			make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	-- spin forever (until the rays are destroyed)
	TweenService:Create(holder, TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	return holder
end

return Trophy
