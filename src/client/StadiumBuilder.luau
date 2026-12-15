--!strict
--[[
	StadiumBuilder: builds someone's stadium on this screen only, from plain
	parts (nothing to upload), far away from the main stadium.

	Four grounds (see Shared/Stadiums.luau). The paid three are modelled on
	real ground sizes and layouts but are original designs:
	  * Rec Ground          one small stand, a rail and four lamp posts
	  * Harbourside Ground  compact: four separate single-tier stands with
	                        open corners, tight to the pitch, corner pylons
	  * Foundry Park        big city ground: two- and three-tier sides and a
	                        huge single-tier end behind a red-brick gabled front
	  * Crown Hill Arena    a giant: towering three-tier main stand, a vast
	                        single-tier end ("The Hill"), filled-in corners,
	                        big screens

	Your trophies stand on a stage on the pitch, rarest in the middle.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Stadiums = require(ReplicatedStorage.Shared.Stadiums)
local TrophyModel = require(script.Parent.TrophyModel)

local StadiumBuilder = {}

StadiumBuilder.ORIGIN = CFrame.new(0, 1, 4000) -- far from the main stadium
local O = StadiumBuilder.ORIGIN

local LENGTH, WIDTH = 105, 68
local ROW_D, RISE = 0.9, 0.5 -- each row of seats: depth and step height
local CONCRETE = Color3.fromRGB(70, 74, 84)
local DARK = Color3.fromRGB(22, 26, 36)
local WHITE = Color3.fromRGB(245, 245, 245)
local BRICK = Color3.fromRGB(138, 62, 44)

export type Built = {
	model: Model,
	focus: Vector3, -- the trophy stage
	radius: number, -- how far out the wide camera orbits
	height: number,
	spinners: { Model },
	partyLights: { Light },
	partyParts: { BasePart },
}

type Colors = { seat: Color3, seatAlt: Color3, accent: Color3, light: Color3 }

local function rgb(t: { number }?): Color3
	if not t then
		return WHITE
	end
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- Pitch ------------------------------------------------------------------------
local GRASS_A = Color3.fromRGB(44, 128, 56)
local GRASS_B = Color3.fromRGB(56, 146, 66)

local function grass(model: Model, size: Vector3, at: Vector3, color: Color3)
	part(model, { Name = "Grass", Size = size, CFrame = O * CFrame.new(at), Color = color, Material = Enum.Material.Grass })
end

local function buildPitch(model: Model, pattern: number)
	part(model, { Name = "Ground", Size = Vector3.new(320, 1, 260), CFrame = O * CFrame.new(0, -1.1, 0), Color = Color3.fromRGB(36, 40, 50), Material = Enum.Material.Concrete })
	grass(model, Vector3.new(LENGTH + 14, 1, WIDTH + 14), Vector3.new(0, -0.6, 0), Color3.fromRGB(38, 110, 48))
	local name = Stadiums.OPTIONS.pitch[pattern].name
	if name == "Plain" then
		grass(model, Vector3.new(LENGTH, 1, WIDTH), Vector3.new(0, -0.5, 0), GRASS_A)
	elseif name == "Checks" then
		local nx, nz = 14, 8
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local w, d = LENGTH / nx, WIDTH / nz
				grass(model, Vector3.new(w, 1, d), Vector3.new(-LENGTH / 2 + w * (i + 0.5), -0.5, -WIDTH / 2 + d * (j + 0.5)), if (i + j) % 2 == 0 then GRASS_A else GRASS_B)
			end
		end
	elseif name == "Rings" then
		grass(model, Vector3.new(LENGTH, 1, WIDTH), Vector3.new(0, -0.5, 0), GRASS_A)
		local ring = 0
		for d = 64, 8, -8 do
			ring += 1
			local p = part(model, { Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, d, d), Color = if ring % 2 == 1 then GRASS_B else GRASS_A, Material = Enum.Material.Grass })
			p.CFrame = O * CFrame.new(0, -0.045 + ring * 0.004, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
	else
		local stripes = if name == "Wide stripes" then 8 else 14
		local w = LENGTH / stripes
		for i = 0, stripes - 1 do
			grass(model, Vector3.new(w, 1, WIDTH), Vector3.new(-LENGTH / 2 + w * (i + 0.5), -0.5, 0), if i % 2 == 0 then GRASS_A else GRASS_B)
		end
	end

	local t = 0.3
	local function line(size: Vector3, pos: Vector3)
		part(model, { Name = "Line", Size = size, CFrame = O * CFrame.new(pos), Color = WHITE })
	end
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.03, WIDTH / 2))
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.03, -WIDTH / 2))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(LENGTH / 2, 0.03, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(-LENGTH / 2, 0.03, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(0, 0.03, 0))
	for _, side in { -1, 1 } do
		line(Vector3.new(t, 0.05, 40.3), Vector3.new(side * (LENGTH / 2 - 16.5), 0.03, 0))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.03, 20.15))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.03, -20.15))
		local gx = side * (LENGTH / 2 + 0.2)
		for _, z in { 3.66, -3.66 } do
			part(model, { Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.44, 0.25, 0.25), CFrame = O * CFrame.new(gx, 1.22, z) * CFrame.Angles(0, 0, math.pi / 2), Color = WHITE })
		end
		part(model, { Name = "Bar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7.57, 0.25, 0.25), CFrame = O * CFrame.new(gx, 2.44, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = WHITE })
		part(model, { Name = "Net", Size = Vector3.new(1.8, 2.44, 7.32), CFrame = O * CFrame.new(gx + side * 1, 1.22, 0), Color = WHITE, Transparency = 0.75, Material = Enum.Material.ForceField })
	end
	for i = 1, 40 do
		local a = (i / 40) * math.pi * 2
		part(model, { Name = "Circle", Size = Vector3.new(t, 0.05, 1.5), CFrame = O * CFrame.new(math.cos(a) * 9.15, 0.03, math.sin(a) * 9.15) * CFrame.Angles(0, -a, 0), Color = WHITE })
	end
end

-- Stands -----------------------------------------------------------------------
type StandSpec = {
	length: number,
	setback: number, -- gap between the touchline and the front row
	tiers: { number }, -- rows in each tier, bottom first
	roof: boolean,
	roofLift: number?, -- extra height between top row and roof
	facade: "brick" | "glass" | "metal",
	gables: boolean?, -- brick gables along the top of the back wall
	pillars: boolean?, -- old-style roof pillars along the front
	roofLights: boolean?, -- floodlights fixed under the roof edge
	sign: string?, -- text on the roof front
}

type Ctx = { model: Model, colors: Colors, built: Built }

-- `edge` is the middle of the touchline the stand faces; `outward` points away from the pitch.
local function stand(ctx: Ctx, edge: Vector3, outward: Vector3, spec: StandSpec)
	local model, colors = ctx.model, ctx.colors
	-- Local frame: X along the stand, +Z away from the pitch, Y up.
	local frame = O * CFrame.lookAt(edge, edge - outward)
	local len = spec.length
	local z0, y0 = spec.setback, 0.6
	local maxTop, backZ = 0, z0
	local firstFront = z0
	for i, rows in spec.tiers do
		if i > 1 then
			-- slab under an upper tier, with a glowing fascia on its front
			part(model, { Name = "Slab", Size = Vector3.new(len, 1.2, rows * ROW_D), CFrame = frame * CFrame.new(0, y0 - 0.6, z0 + rows * ROW_D / 2), Color = CONCRETE, Material = Enum.Material.Concrete })
			local fascia = part(model, { Name = "Fascia", Size = Vector3.new(len, 0.35, 0.2), CFrame = frame * CFrame.new(0, y0 - 0.6, z0 - 0.05), Color = colors.accent, Material = Enum.Material.Neon })
			table.insert(ctx.built.partyParts, fascia)
		end
		for j = 0, rows - 1 do
			local top = y0 + (j + 1) * RISE
			local floor = if i == 1 then -0.5 else y0
			part(model, {
				Name = "Row",
				Size = Vector3.new(len, top - floor, ROW_D),
				CFrame = frame * CFrame.new(0, (top + floor) / 2, z0 + j * ROW_D + ROW_D / 2),
				Color = if j % 2 == 0 then colors.seat else colors.seatAlt,
				Material = Enum.Material.SmoothPlastic,
			})
		end
		local tierBack = z0 + rows * ROW_D
		local tierTop = y0 + rows * RISE
		backZ = math.max(backZ, tierBack)
		maxTop = math.max(maxTop, tierTop)
		if i < #spec.tiers then
			-- executive boxes: a glass band behind this tier, under the next
			part(model, { Name = "Boxes", Size = Vector3.new(len, 2.4, 0.4), CFrame = frame * CFrame.new(0, tierTop + 1.2, tierBack + 0.2), Color = Color3.fromRGB(150, 190, 230), Material = Enum.Material.Glass, Transparency = 0.3 })
			-- the next tier overhangs this one by 40%
			z0 = z0 + rows * ROW_D * 0.6
			y0 = tierTop + 3
		end
	end

	-- Back wall
	local wallH = maxTop + (spec.roofLift or 3) + 1
	local wallColor = if spec.facade == "brick" then BRICK elseif spec.facade == "glass" then Color3.fromRGB(40, 60, 90) else DARK
	local wallMat = if spec.facade == "brick" then Enum.Material.Brick elseif spec.facade == "glass" then Enum.Material.Glass else Enum.Material.Metal
	part(model, { Name = "BackWall", Size = Vector3.new(len + 1, wallH + 0.5, 1), CFrame = frame * CFrame.new(0, wallH / 2 - 0.5, backZ + 0.5), Color = wallColor, Material = wallMat, Transparency = if spec.facade == "glass" then 0.15 else 0 })
	if spec.facade == "glass" then
		for k = 1, 3 do
			local band = part(model, { Name = "GlassBand", Size = Vector3.new(len + 1.2, 0.3, 1.2), CFrame = frame * CFrame.new(0, wallH * k / 4, backZ + 0.5), Color = colors.accent, Material = Enum.Material.Neon })
			table.insert(ctx.built.partyParts, band)
		end
	end
	if spec.gables then
		-- a row of brick gables, each a square turned 45° with half sticking up
		local count = math.floor(len / 9)
		for k = 0, count - 1 do
			local x = -len / 2 + len * (k + 0.5) / count
			part(model, { Name = "Gable", Size = Vector3.new(5, 5, 1.2), CFrame = frame * CFrame.new(x, wallH, backZ + 0.5) * CFrame.Angles(0, 0, math.pi / 4), Color = BRICK, Material = Enum.Material.Brick })
			part(model, { Name = "GableStone", Size = Vector3.new(1.4, 1.4, 1.3), CFrame = frame * CFrame.new(x, wallH + 0.8, backZ + 0.5), Color = Color3.fromRGB(220, 210, 190), Material = Enum.Material.Limestone })
		end
		part(model, { Name = "Cornice", Size = Vector3.new(len + 1.4, 0.6, 1.5), CFrame = frame * CFrame.new(0, wallH - 1.6, backZ + 0.5), Color = Color3.fromRGB(220, 210, 190), Material = Enum.Material.Limestone })
	end

	if spec.roof then
		local roofY = maxTop + (spec.roofLift or 3)
		local front = firstFront + 1.5
		local depth = backZ + 1 - front
		local roof = part(model, { Name = "Roof", Size = Vector3.new(len + 2, 0.8, depth), CFrame = frame * CFrame.new(0, roofY, front + depth / 2) * CFrame.Angles(math.rad(4), 0, 0), Color = DARK, Material = Enum.Material.Metal })
		roof.CastShadow = true
		local edgeY = roofY + math.sin(math.rad(4)) * depth / 2 -- the roof rises towards the pitch
		local edgePart = part(model, { Name = "RoofEdge", Size = Vector3.new(len + 2, 0.6, 0.4), CFrame = frame * CFrame.new(0, edgeY, front), Color = colors.accent, Material = Enum.Material.Neon })
		table.insert(ctx.built.partyParts, edgePart)
		if spec.pillars then
			local count = math.max(2, math.floor(len / 22))
			for k = 0, count do
				local x = -len / 2 + len * k / count
				part(model, { Name = "Pillar", Size = Vector3.new(0.6, edgeY, 0.6), CFrame = frame * CFrame.new(x, edgeY / 2, front + 0.6), Color = WHITE, Material = Enum.Material.Metal })
			end
		end
		if spec.roofLights then
			local strip = part(model, { Name = "RoofLights", Size = Vector3.new(len * 0.9, 0.5, 0.5), CFrame = frame * CFrame.new(0, edgeY - 0.6, front + 0.6), Color = colors.light, Material = Enum.Material.Neon })
			table.insert(ctx.built.partyParts, strip)
			for k = -1, 1 do
				local holder = part(model, { Name = "Lamp", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.lookAt((frame * CFrame.new(k * len * 0.3, edgeY - 1, front)).Position, (O * CFrame.new(0, 0, 0)).Position) })
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Front
				light.Angle = 70
				light.Range = 60
				light.Brightness = 4
				light.Color = colors.light
				light.Parent = holder
				table.insert(ctx.built.partyLights, light)
			end
		end
		if spec.sign then
			local board = part(model, { Name = "Sign", Size = Vector3.new(math.min(len * 0.6, 60), 2.4, 0.3), CFrame = frame * CFrame.new(0, edgeY + 1.6, front), Color = DARK })
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.LightInfluence = 0
			gui.Brightness = 2
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 25
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.TextScaled = true
			text.Text = spec.sign
			text.TextColor3 = colors.accent
			text.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
			text.Parent = gui
			gui.Parent = board
		end
	end
end

-- Stand a little stand in a corner, angled at 45° to fill the gap.
local function corner(ctx: Ctx, sx: number, sz: number, rows: { number }, roof: boolean)
	local out = Vector3.new(sx, 0, sz).Unit
	local edge = Vector3.new(sx * (LENGTH / 2 + 2), 0, sz * (WIDTH / 2 + 2)) + out * 6
	stand(ctx, edge, out, { length = 22, setback = 0, tiers = rows, roof = roof, facade = "metal", roofLift = 3 })
end

local function pylon(ctx: Ctx, sx: number, sz: number, height: number, distance: number)
	local base = Vector3.new(sx * (LENGTH / 2 + distance), 0, sz * (WIDTH / 2 + distance))
	part(ctx.model, { Name = "Mast", Size = Vector3.new(1, height, 1), CFrame = O * CFrame.new(base + Vector3.new(0, height / 2, 0)), Color = Color3.fromRGB(70, 76, 90), Material = Enum.Material.Metal })
	local head = part(ctx.model, {
		Name = "Lamp",
		Size = Vector3.new(5, 3, 0.6),
		CFrame = O * CFrame.lookAt(base + Vector3.new(0, height + 1, 0), Vector3.zero),
		Color = ctx.colors.light,
		Material = Enum.Material.Neon,
	})
	table.insert(ctx.built.partyParts, head)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = 70
	light.Range = 70
	light.Brightness = 5
	light.Color = ctx.colors.light
	light.Parent = head
	table.insert(ctx.built.partyLights, light)
end

local function screen(ctx: Ctx, at: Vector3, text: string)
	local board = part(ctx.model, { Name = "BigScreen", Size = Vector3.new(16, 7, 0.6), CFrame = O * CFrame.lookAt(at, Vector3.new(0, at.Y * 0.5, 0)), Color = DARK })
	part(ctx.model, { Name = "ScreenPole", Size = Vector3.new(0.8, at.Y, 0.8), CFrame = O * CFrame.new(at.X, at.Y / 2, at.Z) * CFrame.new(Vector3.new(at.X, 0, at.Z).Unit * 1), Color = DARK, Material = Enum.Material.Metal })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2.5
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(6, 10, 20)
	label.TextScaled = true
	label.TextColor3 = ctx.colors.accent
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

local function rail(ctx: Ctx)
	local h = 1
	for _, sz in { -1, 1 } do
		part(ctx.model, { Name = "Rail", Size = Vector3.new(LENGTH + 10, 0.2, 0.2), CFrame = O * CFrame.new(0, h, sz * (WIDTH / 2 + 5)), Color = WHITE, Material = Enum.Material.Metal })
	end
	for _, sx in { -1, 1 } do
		part(ctx.model, { Name = "Rail", Size = Vector3.new(0.2, 0.2, WIDTH + 10), CFrame = O * CFrame.new(sx * (LENGTH / 2 + 5), h, 0), Color = WHITE, Material = Enum.Material.Metal })
	end
end

-- The four grounds -------------------------------------------------------------
local N, S, E, W = Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
local function sideEdge(dir: Vector3): Vector3
	return Vector3.new(dir.X * LENGTH / 2, 0, dir.Z * WIDTH / 2)
end

local LAYOUTS: { [string]: (Ctx, string) -> (number, number) } = {
	rec = function(ctx, sign)
		stand(ctx, sideEdge(N), N, { length = 34, setback = 5, tiers = { 6 }, roof = true, pillars = true, facade = "metal", sign = sign })
		rail(ctx)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				pylon(ctx, sx * 0.55, sz, 14, 6)
			end
		end
		return 85, 34
	end,

	-- Compact: four separate single-tier stands, open corners, right on the pitch.
	harbour = function(ctx, sign)
		stand(ctx, sideEdge(N), N, { length = 92, setback = 3, tiers = { 15 }, roof = true, facade = "glass", roofLift = 3, sign = sign })
		stand(ctx, sideEdge(S), S, { length = 92, setback = 3, tiers = { 12 }, roof = true, facade = "metal", roofLift = 2.5 })
		stand(ctx, sideEdge(E), E, { length = 58, setback = 3, tiers = { 11 }, roof = true, facade = "metal", roofLift = 2.5 })
		stand(ctx, sideEdge(W), W, { length = 58, setback = 3, tiers = { 11 }, roof = true, facade = "metal", roofLift = 2.5 })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				pylon(ctx, sx, sz, 30, 9)
			end
		end
		return 100, 42
	end,

	-- Big city ground: tiered sides, a huge single-tier end behind a brick gabled front.
	foundry = function(ctx, sign)
		stand(ctx, sideEdge(N), N, { length = 104, setback = 4, tiers = { 12, 9, 8 }, roof = true, facade = "metal", roofLights = true, roofLift = 4, sign = sign })
		stand(ctx, sideEdge(S), S, { length = 104, setback = 4, tiers = { 14, 11 }, roof = true, facade = "metal", roofLights = true, roofLift = 4 })
		stand(ctx, sideEdge(E), E, { length = 66, setback = 4, tiers = { 34 }, roof = true, facade = "brick", gables = true, roofLights = true, roofLift = 4 })
		stand(ctx, sideEdge(W), W, { length = 66, setback = 4, tiers = { 13, 10 }, roof = true, facade = "metal", roofLights = true, roofLift = 4 })
		return 118, 50
	end,

	-- A giant: three-tier main stand, a vast single-tier end, filled corners.
	crown = function(ctx, sign)
		stand(ctx, sideEdge(N), N, { length = 112, setback = 5, tiers = { 15, 11, 15 }, roof = true, facade = "glass", roofLights = true, roofLift = 5, sign = sign })
		stand(ctx, sideEdge(S), S, { length = 108, setback = 5, tiers = { 15, 13 }, roof = true, facade = "metal", roofLights = true, roofLift = 4 })
		stand(ctx, sideEdge(W), W, { length = 70, setback = 5, tiers = { 38 }, roof = true, facade = "metal", roofLights = true, roofLift = 5 })
		stand(ctx, sideEdge(E), E, { length = 70, setback = 5, tiers = { 15, 14 }, roof = true, facade = "metal", roofLights = true, roofLift = 4 })
		corner(ctx, -1, -1, { 15, 10 }, true)
		corner(ctx, 1, -1, { 15, 10 }, true)
		corner(ctx, 1, 1, { 15, 10 }, true)
		return 135, 60
	end,
}

-- Trophy stage: rarest in the middle, the rest stepping down either side.
local ORDER = { 1, 3, 5, 7, 6, 4, 2 }

local function buildStage(ctx: Ctx, trophies: { number }): Vector3
	local centre = Vector3.new(0, 0, 8)
	local spacing = 5.5
	local width = spacing * #ORDER + 4
	part(ctx.model, { Name = "Stage", Size = Vector3.new(width, 0.6, 10), CFrame = O * CFrame.new(centre + Vector3.new(0, 0.3, 0)), Color = DARK, Material = Enum.Material.Marble })
	local edge = part(ctx.model, { Name = "StageEdge", Size = Vector3.new(width + 0.1, 0.15, 10.1), CFrame = O * CFrame.new(centre + Vector3.new(0, 0.5, 0)), Color = ctx.colors.accent, Material = Enum.Material.Neon })
	table.insert(ctx.built.partyParts, edge)
	for slot, tier in ORDER do
		if tier <= #Config.TIERS then
			local x = (slot - (#ORDER + 1) / 2) * spacing
			local t = TrophyModel.build(tier, trophies[tier] or 0, O * CFrame.new(centre + Vector3.new(x, 0.6, 0)))
			t.model.Parent = ctx.model
			if t.spinner then
				table.insert(ctx.built.spinners, t.spinner)
			end
		end
	end
	return centre + Vector3.new(0, 3, 0)
end

function StadiumBuilder.build(view: Stadiums.View): Built
	local old = Workspace:FindFirstChild("MyStadium")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "MyStadium"

	local o = Stadiums.OPTIONS
	local seat = rgb(o.seats[view.custom.seats].rgb)
	local accent = rgb(o.accent[view.custom.accent].rgb)
	local lightChoice = o.lights[view.custom.lights]
	local colors: Colors = {
		seat = seat,
		seatAlt = seat:Lerp(Color3.new(0, 0, 0), 0.18),
		accent = accent,
		light = if lightChoice.rgb then rgb(lightChoice.rgb) else accent,
	}
	local built: Built = { model = model, focus = Vector3.zero, radius = 100, height = 40, spinners = {}, partyLights = {}, partyParts = {} }
	local ctx: Ctx = { model = model, colors = colors, built = built }

	local info = Stadiums.byId(view.stadium) or Stadiums.LIST[1]
	buildPitch(model, view.custom.pitch)
	local sign = string.upper(info.name)
	local radius, height = LAYOUTS[info.id](ctx, sign)
	built.radius, built.height = radius, height

	local total = 0
	for _, n in view.trophies do
		total += n
	end
	if info.id == "crown" then
		screen(ctx, Vector3.new(-LENGTH / 2 - 8, 22, -WIDTH / 2 - 8), `{string.upper(view.ownerName)}\n{total} TROPHIES`)
		screen(ctx, Vector3.new(LENGTH / 2 + 8, 22, WIDTH / 2 + 8), `{string.upper(view.ownerName)}\n{total} TROPHIES`)
	end

	built.focus = (O * CFrame.new(buildStage(ctx, view.trophies))).Position
	model.Parent = Workspace
	return built
end

function StadiumBuilder.clear()
	local old = Workspace:FindFirstChild("MyStadium")
	if old then
		old:Destroy()
	end
end

return StadiumBuilder
