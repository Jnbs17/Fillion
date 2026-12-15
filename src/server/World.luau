--!strict
--[[
	World: builds the little floodlit pitch you see behind the quiz.
	Pure decoration, made from plain parts so there are no assets to upload.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local World = {}

local LENGTH, WIDTH = 105, 68 -- a real pitch is about 105 x 68 metres

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function World.build()
	if Workspace:FindFirstChild("Pitch") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Pitch"

	-- Mown stripes
	local stripes = 12
	local stripeLen = LENGTH / stripes
	for i = 0, stripes - 1 do
		part({
			Name = "Stripe",
			Size = Vector3.new(stripeLen, 1, WIDTH),
			Position = Vector3.new(-LENGTH / 2 + stripeLen * (i + 0.5), -0.5, 0),
			Color = if i % 2 == 0 then Color3.fromRGB(46, 125, 50) else Color3.fromRGB(56, 142, 60),
			Material = Enum.Material.Grass,
			Parent = model,
		})
	end
	-- Grass beyond the lines
	part({
		Name = "Surround",
		Size = Vector3.new(LENGTH + 30, 1, WIDTH + 30),
		Position = Vector3.new(0, -0.6, 0),
		Color = Color3.fromRGB(38, 105, 44),
		Material = Enum.Material.Grass,
		Parent = model,
	})

	-- White lines
	local white = Color3.fromRGB(245, 245, 245)
	local function line(size: Vector3, pos: Vector3)
		part({ Name = "Line", Size = size, Position = pos, Color = white, Material = Enum.Material.SmoothPlastic, Parent = model })
	end
	local t = 0.3
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.02, WIDTH / 2))
	line(Vector3.new(LENGTH, 0.05, t), Vector3.new(0, 0.02, -WIDTH / 2))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(LENGTH / 2, 0.02, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(-LENGTH / 2, 0.02, 0))
	line(Vector3.new(t, 0.05, WIDTH), Vector3.new(0, 0.02, 0))
	for _, side in { -1, 1 } do
		-- penalty box (16.5 x 40.3)
		local x = side * (LENGTH / 2 - 16.5)
		line(Vector3.new(t, 0.05, 40.3), Vector3.new(x, 0.02, 0))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.02, 20.15))
		line(Vector3.new(16.5, 0.05, t), Vector3.new(side * (LENGTH / 2 - 8.25), 0.02, -20.15))
		-- goal frame
		local gx = side * (LENGTH / 2 + 0.5)
		part({ Name = "Post", Size = Vector3.new(0.3, 2.44, 0.3), Position = Vector3.new(gx, 1.22, 3.66), Color = white, Parent = model })
		part({ Name = "Post", Size = Vector3.new(0.3, 2.44, 0.3), Position = Vector3.new(gx, 1.22, -3.66), Color = white, Parent = model })
		part({ Name = "Bar", Size = Vector3.new(0.3, 0.3, 7.32), Position = Vector3.new(gx, 2.44, 0), Color = white, Parent = model })
	end
	-- Centre circle (ring of short segments)
	local segments = 40
	for i = 1, segments do
		local a = (i / segments) * math.pi * 2
		local p = part({
			Name = "Circle",
			Size = Vector3.new(t, 0.05, 1.5),
			Color = white,
			Parent = model,
		})
		p.CFrame = CFrame.new(math.cos(a) * 9.15, 0.02, math.sin(a) * 9.15) * CFrame.Angles(0, -a, 0)
	end
	-- Ball on the centre spot
	part({
		Name = "Ball",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.9, 0.9, 0.9),
		Position = Vector3.new(0, 0.45, 0),
		Color = white,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})

	-- Lift it a stud so it sits above Studio's default Baseplate, if there is one.
	model:PivotTo(model:GetPivot() + Vector3.new(0, 1, 0))
	model.Parent = Workspace

	-- Evening match lighting
	Lighting.ClockTime = 19.2
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(70, 80, 100)
	Lighting.OutdoorAmbient = Color3.fromRGB(90, 100, 120)
end

return World
