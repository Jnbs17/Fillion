--!strict
--[[
	World: builds the floodlit stadium you see behind the quiz.
	Pure decoration, made from plain parts so there are no assets to upload.
	Change the colours below to restyle it.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local World = {}

local LENGTH, WIDTH = 105, 68 -- a real pitch is about 105 x 68 metres
local LIME = Color3.fromRGB(212, 255, 58)
local NAVY = Color3.fromRGB(14, 22, 40)
local WHITE = Color3.fromRGB(245, 245, 245)
local CROWD = {
	Color3.fromRGB(212, 255, 58),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(30, 50, 90),
	Color3.fromRGB(60, 90, 150),
	Color3.fromRGB(200, 60, 70),
	Color3.fromRGB(25, 30, 45),
}

local function part(props: { [string]: any }): Part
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
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

local function buildPitch(model: Model)
	local stripes = 14
	local stripeLen = LENGTH / stripes
	for i = 0, stripes - 1 do
		part({
			Name = "Stripe",
			Size = Vector3.new(stripeLen, 1, WIDTH),
			Position = Vector3.new(-LENGTH / 2 + stripeLen * (i + 0.5), -0.5, 0),
			Color = if i % 2 == 0 then Color3.fromRGB(40, 120, 52) else Color3.fromRGB(52, 138, 62),
			Material = Enum.Material.Grass,
			Parent = model,
		})
	end
	part({
		Name = "Surround",
		Size = Vector3.new(LENGTH + 16, 1, WIDTH + 16),
		Position = Vector3.new(0, -0.55, 0),
		Color = Color3.fromRGB(34, 98, 44),
		Material = Enum.Material.Grass,
		Parent = model,
	})

	local t = 0.3
	local function line(size: Vector3, pos: Vector3)
		part({ Name = "Line", Size = size, Position = pos, Color = WHITE, Parent = model })
	end
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.02, WIDTH / 2))
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.02, -WIDTH / 2))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(LENGTH / 2, 0.02, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(-LENGTH / 2, 0.02, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(0, 0.02, 0))
	for _, side in { -1, 1 } do
		line(Vector3.new(t, 0.05, 40.3), Vector3.new(side * (LENGTH / 2 - 16.5), 0.02, 0))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.02, 20.15))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.02, -20.15))
		line(Vector3.new(t, 0.05, 18.3), Vector3.new(side * (LENGTH / 2 - 5.5), 0.02, 0))
		line(Vector3.new(5.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 2.75), 0.02, 9.15))
		line(Vector3.new(5.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 2.75), 0.02, -9.15))
		-- goal frame + net
		local gx = side * (LENGTH / 2 + 0.2)
		part({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.44, 0.25, 0.25), CFrame = CFrame.new(gx, 1.22, 3.66) * CFrame.Angles(0, 0, math.pi / 2), Color = WHITE, Parent = model })
		part({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.44, 0.25, 0.25), CFrame = CFrame.new(gx, 1.22, -3.66) * CFrame.Angles(0, 0, math.pi / 2), Color = WHITE, Parent = model })
		part({ Name = "Bar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7.57, 0.25, 0.25), CFrame = CFrame.new(gx, 2.44, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = WHITE, Parent = model })
		part({ Name = "Net", Size = Vector3.new(1.8, 2.44, 7.32), Position = Vector3.new(gx + side * 1, 1.22, 0), Color = WHITE, Transparency = 0.75, Material = Enum.Material.ForceField, Parent = model })
	end
	local segments = 48
	for i = 1, segments do
		local a = (i / segments) * math.pi * 2
		local p = part({ Name = "Circle", Size = Vector3.new(t, 0.05, 1.25), Color = WHITE, Parent = model })
		p.CFrame = CFrame.new(math.cos(a) * 9.15, 0.02, math.sin(a) * 9.15) * CFrame.Angles(0, -a, 0)
	end
	part({ Name = "Ball", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), Position = Vector3.new(0, 0.45, 0), Color = WHITE, Parent = model })
end

-- One stand: stepped tiers full of fans, with a roof and a neon edge.
local function buildStand(model: Model, rng: Random, centre: CFrame, length: number)
	local tiers = 6
	for tier = 1, tiers do
		local depth = 3
		local height = tier * 1.8
		local z = 10 + tier * depth -- distance back from the pitch edge
		local tierCF = centre * CFrame.new(0, height / 2 - 0.5, z)
		part({ Name = "Tier", Size = Vector3.new(length + tier * 4, height, depth), CFrame = tierCF, Color = Color3.fromRGB(28, 34, 48), Material = Enum.Material.Concrete, Parent = model })
		-- fans
		local seatsLen = length + tier * 4 - 4
		local spacing = 2.6
		local count = math.floor(seatsLen / spacing)
		for i = 0, count - 1 do
			if rng:NextNumber() < 0.82 then
				local x = -seatsLen / 2 + spacing * (i + 0.5) + rng:NextNumber(-0.4, 0.4)
				part({
					Name = "Fan",
					Size = Vector3.new(1.1, rng:NextNumber(1.4, 1.9), 0.9),
					CFrame = centre * CFrame.new(x, height + 0.8, z),
					Color = CROWD[rng:NextInteger(1, #CROWD)],
					Material = Enum.Material.SmoothPlastic,
					Parent = model,
				})
			end
		end
	end
	local backZ = 10 + tiers * 3 + 3
	local roofLen = length + tiers * 4 + 6
	part({ Name = "BackWall", Size = Vector3.new(roofLen, 22, 1), CFrame = centre * CFrame.new(0, 10, backZ), Color = NAVY, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "Roof", Size = Vector3.new(roofLen, 1, 16), CFrame = centre * CFrame.new(0, 21, backZ - 7) * CFrame.Angles(math.rad(-8), 0, 0), Color = NAVY, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "RoofEdge", Size = Vector3.new(roofLen, 0.4, 0.4), CFrame = centre * CFrame.new(0, 19.9, backZ - 15), Color = LIME, Material = Enum.Material.Neon, Parent = model })
end

-- Advertising boards around the pitch, saying FILLION.
local function buildBoards(model: Model)
	local function board(cf: CFrame, length: number)
		local b = part({ Name = "Board", Size = Vector3.new(length, 1.2, 0.3), CFrame = cf, Color = NAVY, Material = Enum.Material.SmoothPlastic, Parent = model })
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Brightness = 2
		gui.PixelsPerStud = 30
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = NAVY
		label.TextColor3 = LIME
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
		label.Text = string.rep("FILLION  ·  NAME THE PLAYER  ·  ", math.max(1, math.floor(length / 30)))
		label.Parent = gui
		gui.Parent = b
	end
	-- Front faces point towards the pitch (CFrame.lookAt makes -Z face the target).
	board(CFrame.lookAt(Vector3.new(0, 0.6, WIDTH / 2 + 5), Vector3.new(0, 0.6, 0)), LENGTH)
	board(CFrame.lookAt(Vector3.new(0, 0.6, -WIDTH / 2 - 5), Vector3.new(0, 0.6, 0)), LENGTH)
	board(CFrame.lookAt(Vector3.new(LENGTH / 2 + 5, 0.6, 0), Vector3.new(0, 0.6, 0)), WIDTH)
	board(CFrame.lookAt(Vector3.new(-LENGTH / 2 - 5, 0.6, 0), Vector3.new(0, 0.6, 0)), WIDTH)
end

local function buildFloodlights(model: Model)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = Vector3.new(sx * (LENGTH / 2 + 22), 0, sz * (WIDTH / 2 + 22))
			part({ Name = "Mast", Size = Vector3.new(1.2, 40, 1.2), Position = base + Vector3.new(0, 20, 0), Color = Color3.fromRGB(60, 66, 80), Material = Enum.Material.Metal, Parent = model })
			local headPos = base + Vector3.new(0, 41, 0)
			local head = part({
				Name = "Lamp",
				Size = Vector3.new(8, 5, 0.8),
				CFrame = CFrame.lookAt(headPos, Vector3.new(0, 0, 0)),
				Color = Color3.fromRGB(255, 250, 230),
				Material = Enum.Material.Neon,
				Parent = model,
			})
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Front
			light.Angle = 75
			light.Range = 60
			light.Brightness = 6
			light.Color = Color3.fromRGB(255, 248, 225)
			light.Shadows = false
			light.Parent = head
		end
	end
end

local function setupLighting()
	Lighting.ClockTime = 20.6 -- evening kick-off
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(60, 70, 95)
	Lighting.OutdoorAmbient = Color3.fromRGB(80, 90, 120)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5

	local function effect(className: string, props: { [string]: any })
		local existing = Lighting:FindFirstChildOfClass(className)
		local e = existing or Instance.new(className)
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.32, Offset = 0.1, Color = Color3.fromRGB(110, 125, 160), Decay = Color3.fromRGB(40, 50, 80), Glare = 0.4, Haze = 1.6 })
	effect("BloomEffect", { Intensity = 0.8, Size = 30, Threshold = 1.2 })
	effect("ColorCorrectionEffect", { Contrast = 0.12, Saturation = 0.12, Brightness = 0.02, TintColor = Color3.fromRGB(235, 242, 255) })
	-- Soft focus on the far stands so the quiz screens stand out
	effect("DepthOfFieldEffect", { FarIntensity = 0.35, FocusDistance = 45, InFocusRadius = 30, NearIntensity = 0 })
end

function World.build()
	if Workspace:FindFirstChild("Stadium") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Stadium"
	local rng = Random.new(7) -- same crowd every time

	buildPitch(model)
	buildBoards(model)
	-- Stands face the pitch: CFrame.lookAt from the pitch edge outwards, then tiers go "back" (+Z)
	local function standAt(edge: Vector3, length: number)
		local outward = Vector3.new(edge.X, 0, edge.Z).Unit
		buildStand(model, rng, CFrame.lookAt(edge, edge - outward) * CFrame.new(0, 0, -4), length)
	end
	standAt(Vector3.new(0, 0, WIDTH / 2), LENGTH + 10)
	standAt(Vector3.new(0, 0, -WIDTH / 2), LENGTH + 10)
	standAt(Vector3.new(LENGTH / 2, 0, 0), WIDTH + 10)
	standAt(Vector3.new(-LENGTH / 2, 0, 0), WIDTH + 10)
	buildFloodlights(model)

	-- Lift it a stud so it sits above Studio's default Baseplate, if there is one.
	model:PivotTo(model:GetPivot() + Vector3.new(0, 1, 0))
	model.Parent = Workspace

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
	end

	setupLighting()
end

return World
