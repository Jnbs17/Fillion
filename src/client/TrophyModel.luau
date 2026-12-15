--!strict
--[[
	TrophyModel: the 3D trophies on show in your stadium, built from plain
	parts (nothing to upload). Original, generic designs.

	The rarer the trophy, the grander it gets:
	  * bigger, on a taller plinth
	  * duller metal -> polished, then glowing trim
	  * a glow (Second Tier up), a slow turntable (Top Flight up),
	    sparkles (Continental Shield up), and for the World Crown tier a beam of
	    light from the sky

	TrophyModel.build(tier, count, cf) returns the model standing on `cf`,
	plus the parts that should slowly spin (StadiumView turns them).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local TrophyModel = {}

local GHOST = Color3.fromRGB(120, 132, 150)

type Look = {
	scale: number, -- trophy size
	plinth: number, -- plinth height in studs
	plinthColor: Color3,
	plinthMaterial: Enum.Material,
	reflect: number,
	material: Enum.Material,
	handles: number, -- handle size (0 = none)
	lid: boolean,
	crown: boolean,
	globe: boolean,
	glow: number, -- PointLight brightness (0 = none)
	spin: boolean,
	sparkle: number, -- particles per second (0 = none)
	beam: boolean,
	trim: boolean, -- neon band on the plinth
}

local WOOD = Color3.fromRGB(70, 46, 30)
local SLATE = Color3.fromRGB(34, 38, 48)
local MARBLE = Color3.fromRGB(236, 236, 240)
local ONYX = Color3.fromRGB(16, 18, 24)

local LOOKS: { Look } = {
	{ scale = 1.00, plinth = 1.2, plinthColor = WOOD, plinthMaterial = Enum.Material.Wood, reflect = 0.05, material = Enum.Material.Metal, handles = 0, lid = false, crown = false, globe = false, glow = 0, spin = false, sparkle = 0, beam = false, trim = false },
	{ scale = 1.18, plinth = 1.5, plinthColor = WOOD, plinthMaterial = Enum.Material.Wood, reflect = 0.12, material = Enum.Material.Metal, handles = 0.32, lid = false, crown = false, globe = false, glow = 0, spin = false, sparkle = 0, beam = false, trim = false },
	{ scale = 1.38, plinth = 1.8, plinthColor = SLATE, plinthMaterial = Enum.Material.Slate, reflect = 0.2, material = Enum.Material.Metal, handles = 0.34, lid = true, crown = false, globe = false, glow = 1, spin = false, sparkle = 0, beam = false, trim = false },
	{ scale = 1.62, plinth = 2.1, plinthColor = SLATE, plinthMaterial = Enum.Material.Slate, reflect = 0.28, material = Enum.Material.Foil, handles = 0.32, lid = true, crown = true, globe = false, glow = 1.5, spin = true, sparkle = 0, beam = false, trim = true },
	{ scale = 1.9, plinth = 2.4, plinthColor = MARBLE, plinthMaterial = Enum.Material.Marble, reflect = 0.35, material = Enum.Material.Foil, handles = 0.5, lid = false, crown = false, globe = false, glow = 2, spin = true, sparkle = 4, beam = false, trim = true },
	{ scale = 2.2, plinth = 2.8, plinthColor = ONYX, plinthMaterial = Enum.Material.Marble, reflect = 0.4, material = Enum.Material.Foil, handles = 0.7, lid = false, crown = false, globe = false, glow = 3, spin = true, sparkle = 8, beam = false, trim = true },
	{ scale = 2.6, plinth = 3.2, plinthColor = ONYX, plinthMaterial = Enum.Material.Marble, reflect = 0.45, material = Enum.Material.Foil, handles = 0, lid = false, crown = false, globe = true, glow = 4, spin = true, sparkle = 14, beam = true, trim = true },
}

local function part(model: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = model
	return p
end

-- Upright cylinder (Roblox cylinders lie along X, so turn them up).
local UP = CFrame.Angles(0, 0, math.pi / 2)
local function disc(model: Instance, at: CFrame, height: number, diameter: number, props: { [string]: any }): Part
	local p = part(model, props)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = at * UP
	return p
end

-- Ellipsoid (a sphere mesh stretched to the part's size).
local function blob(model: Instance, at: CFrame, size: Vector3, props: { [string]: any }): Part
	local p = part(model, props)
	p.Size = size
	p.CFrame = at
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A half-ring handle on one side of the bowl.
local function handle(model: Instance, centre: CFrame, side: number, radius: number, thick: number, props: { [string]: any })
	local segments = 7
	local step = math.pi / segments
	local len = 2 * radius * math.sin(step / 2) * 1.2
	for i = 0, segments - 1 do
		local a = -math.pi / 2 + step * (i + 0.5)
		local pos = Vector3.new(side * radius * math.cos(a), radius * math.sin(a), 0)
		local p = part(model, props)
		p.Size = Vector3.new(thick, len, thick)
		p.CFrame = centre * CFrame.new(pos) * CFrame.Angles(0, 0, side * a)
	end
end

local function label(parent: BasePart, tier: number, count: number, height: number)
	local info = Config.TIERS[tier]
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 54)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.45, 0)
	name.Text = string.upper(info.name)
	name.TextColor3 = if count > 0 then info.color else GHOST
	name.TextScaled = true
	name.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	name.TextStrokeTransparency = 0.4
	name.Parent = gui
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Position = UDim2.fromScale(0, 0.45)
	n.Size = UDim2.new(1, 0, 0.55, 0)
	n.Text = if count > 0 then `×{count}` else "NOT WON YET"
	n.TextColor3 = Color3.new(1, 1, 1)
	n.TextScaled = true
	n.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	n.TextStrokeTransparency = 0.3
	n.Parent = gui
	gui.Parent = parent
end

export type Built = { model: Model, spinner: Model?, height: number }

--[[
	tier 1..7, count = how many of them you've won (0 = not yet: a glass
	outline). `base` is where the plinth stands.
]]
function TrophyModel.build(tier: number, count: number, base: CFrame): Built
	local look = LOOKS[math.clamp(tier, 1, #LOOKS)]
	local color = Config.TIERS[math.clamp(tier, 1, #Config.TIERS)].color
	local won = count > 0
	local model = Instance.new("Model")
	model.Name = `Trophy{tier}`

	-- plinth
	local ph = look.plinth
	local pw = 1.6 + look.scale * 0.9
	local plinth = part(model, {
		Name = "Plinth",
		Size = Vector3.new(pw, ph, pw),
		CFrame = base * CFrame.new(0, ph / 2, 0),
		Color = look.plinthColor,
		Material = look.plinthMaterial,
	})
	part(model, { Name = "PlinthCap", Size = Vector3.new(pw + 0.3, 0.2, pw + 0.3), CFrame = base * CFrame.new(0, ph + 0.1, 0), Color = look.plinthColor, Material = look.plinthMaterial })
	if look.trim then
		part(model, {
			Name = "Trim",
			Size = Vector3.new(pw + 0.06, 0.14, pw + 0.06),
			CFrame = base * CFrame.new(0, ph - 0.35, 0),
			Color = if won then color else GHOST,
			Material = if won then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		})
	end

	-- the trophy itself, in its own model so it can spin
	local cup = Instance.new("Model")
	cup.Name = "Cup"
	cup.Parent = model
	local s = look.scale
	local top = base * CFrame.new(0, ph + 0.2, 0)
	local metal: { [string]: any } = if won
		then { Color = color, Material = look.material, Reflectance = look.reflect }
		else { Color = GHOST, Material = Enum.Material.Glass, Transparency = 0.6 }
	local accent: { [string]: any } = if won and look.trim
		then { Color = color:Lerp(Color3.new(1, 1, 1), 0.5), Material = Enum.Material.Neon }
		else metal

	local y = 0
	disc(cup, top * CFrame.new(0, 0.12 * s, 0), 0.24 * s, 0.95 * s, metal) -- foot
	y = 0.24 * s
	disc(cup, top * CFrame.new(0, y + 0.08 * s, 0), 0.16 * s, 0.6 * s, accent)
	y += 0.16 * s
	local stemH = if look.globe then 0.5 * s else 0.45 * s
	disc(cup, top * CFrame.new(0, y + stemH / 2, 0), stemH, 0.2 * s, metal) -- stem
	y += stemH
	disc(cup, top * CFrame.new(0, y, 0), 0.1 * s, 0.42 * s, accent) -- collar

	local height
	if look.globe then
		-- tall tapering body that opens into a globe held up high
		local bodyH = 1.1 * s
		blob(cup, top * CFrame.new(0, y + bodyH / 2, 0), Vector3.new(0.55 * s, bodyH, 0.55 * s), metal)
		for i = 0, 2 do
			local a = i * (math.pi * 2 / 3)
			local arm = part(cup, metal)
			arm.Size = Vector3.new(0.1 * s, 0.9 * s, 0.1 * s)
			arm.CFrame = top * CFrame.new(0, y + bodyH * 0.8, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0.28 * s, 0, 0) * CFrame.Angles(0, 0, -0.35)
		end
		local globeY = y + bodyH + 0.42 * s
		local globe = blob(cup, top * CFrame.new(0, globeY, 0), Vector3.one * 0.95 * s, metal)
		globe.Name = "Globe"
		if won then
			-- a glowing band round the globe
			disc(cup, top * CFrame.new(0, globeY, 0), 0.08 * s, 0.98 * s, accent)
		end
		height = globeY + 0.5 * s
	else
		local bowlH = (0.85 + (if look.lid then 0.15 else 0)) * s
		local bowlW = 1.05 * s
		local bowlY = y + bowlH * 0.45
		blob(cup, top * CFrame.new(0, bowlY, 0), Vector3.new(bowlW, bowlH, bowlW), metal)
		-- open rim: the top of the bowl is cut flat with a lip
		disc(cup, top * CFrame.new(0, bowlY + bowlH * 0.32, 0), 0.08 * s, bowlW * 0.92, accent)
		height = bowlY + bowlH * 0.36
		if look.handles > 0 then
			local r = look.handles * s
			local centre = top * CFrame.new(0, bowlY + bowlH * 0.05, 0)
			handle(cup, centre * CFrame.new(-bowlW * 0.42, 0, 0), -1, r, 0.09 * s, metal)
			handle(cup, centre * CFrame.new(bowlW * 0.42, 0, 0), 1, r, 0.09 * s, metal)
		end
		if look.lid then
			local lidY = bowlY + bowlH * 0.4
			blob(cup, top * CFrame.new(0, lidY, 0), Vector3.new(bowlW * 0.75, 0.3 * s, bowlW * 0.75), metal)
			blob(cup, top * CFrame.new(0, lidY + 0.22 * s, 0), Vector3.one * 0.18 * s, accent)
			height = lidY + 0.32 * s
		end
		if look.crown then
			for i = 0, 5 do
				local a = i * math.pi / 3
				local spike = part(cup, accent)
				spike.Size = Vector3.one * 0.14 * s
				spike.CFrame = top * CFrame.new(0, height + 0.06 * s, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0.2 * s, 0, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4)
			end
			height += 0.15 * s
		end
	end

	local anchor = cup:GetChildren()[1] :: BasePart
	if won and look.glow > 0 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = look.glow
		light.Range = 6 + look.glow * 3
		light.Shadows = false
		light.Parent = anchor
	end
	if won and look.sparkle > 0 then
		local holder = part(model, { Name = "Sparkles", Size = Vector3.new(pw, 0.2, pw), CFrame = top * CFrame.new(0, height * 0.5, 0), Transparency = 1 })
		local p = Instance.new("ParticleEmitter")
		p.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		p.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		p.LightEmission = 1
		p.Rate = look.sparkle
		p.Lifetime = NumberRange.new(1.2, 2.2)
		p.Speed = NumberRange.new(0.5, 1.5)
		p.SpreadAngle = Vector2.new(180, 180)
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		p.Parent = holder
	end
	if won and look.beam then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 40, 0)
		a0.Parent = plinth
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, ph / 2, 0)
		a1.Parent = plinth
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = 1
		beam.FaceCamera = true
		beam.Width0 = 9
		beam.Width1 = pw * 1.4
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 0.55) })
		beam.Parent = plinth
	end
	label(plinth, tier, count, ph / 2 + 0.2 + height + 1.4)

	cup.WorldPivot = top -- spin about the upright axis through the plinth
	model.PrimaryPart = plinth
	return { model = model, spinner = if won and look.spin then cup else nil, height = ph + 0.2 + height }
end

return TrophyModel
