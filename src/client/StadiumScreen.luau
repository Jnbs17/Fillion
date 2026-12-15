--!strict
--[[
	StadiumScreen: your own stadium, opened from the lobby.

	* shows the stadium (built by StadiumBuilder) with your trophies on stage
	* STADIUMS tab: put a stadium on show, or buy one with Robux
	* CUSTOMISE tab: seats, accent colour, pitch pattern, floodlights
	  (bigger stadiums unlock more options)
	* VISIT: look round the stadiums of other players in this server

	The screen only asks; the server checks ownership and saves.
]]

local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stadiums = require(ReplicatedStorage.Shared.Stadiums)
local Kit = require(script.Parent.Kit)
local Responsive = require(script.Parent.Responsive)
local StadiumBuilder = require(script.Parent.StadiumBuilder)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local StadiumScreen = {}

export type Screen = {
	root: CanvasGroup,
	lobbyButton: TextButton,
	isOpen: () -> boolean,
	open: () -> (),
	close: () -> (),
	updateCamera: (Camera, number) -> (),
}

local TIER_NAMES = { [0] = "FREE", [1] = "LOW TIER", [2] = "MID TIER", [3] = "HIGH TIER" }
local IS_STUDIO = RunService:IsStudio()
-- Button heights: taller on touch screens so they're easy to hit.
local BUTTON_H = if Responsive.touch then 52 else 48
local SMALL_BUTTON_H = if Responsive.touch then 44 else 38

local function rgb(t: { number }?): Color3
	return if t then Color3.fromRGB(t[1], t[2], t[3]) else T.text
end

function StadiumScreen.build(gui: ScreenGui, remotes: Instance, onOpenChanged: () -> ()): Screen
	local ViewEvent = remotes:WaitForChild("StadiumView") :: RemoteEvent
	local NoticeEvent = remotes:WaitForChild("StadiumNotice") :: RemoteEvent
	local Request = remotes:WaitForChild("StadiumRequest") :: RemoteEvent

	local opened = false
	local myView: Stadiums.View? = nil -- your own stadium (for the shop and customising)
	local shown: Stadiums.View? = nil -- the stadium on screen (yours or a visit)
	local built: StadiumBuilder.Built? = nil
	local builtKey = ""
	local tab: "stadiums" | "custom" = "stadiums"
	local cameraMode: "trophies" | "wide" = "trophies"
	local clock = 0
	local snapCamera = false
	local prices: { [number]: number | string } = {}

	-- Lobby button (right side while the lobby is up) ------------------------------
	-- On its own scaled layer, under the level bar and the two lobby chips
	-- (Progression/Controller.luau), so it never sits on top of them.
	local buttonLayer = make("Frame", { Name = "StadiumButton", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	Responsive.fit(buttonLayer)
	local lobbyButton = Kit.button("🏟  MY STADIUM", "primary")
	lobbyButton.AnchorPoint = Vector2.new(1, 0)
	lobbyButton.Size = UDim2.fromOffset(210, BUTTON_H)
	lobbyButton.Visible = false
	lobbyButton.Parent = buttonLayer

	-- Screen ---------------------------------------------------------------------
	local root = make("CanvasGroup", {
		Name = "Stadium",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = gui,
	})
	Responsive.fit(root)

	local header = make("Frame", {
		Position = UDim2.fromOffset(28, 24),
		Size = UDim2.new(0.5, 0, 0, 130),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(Enum.FillDirection.Vertical, 6) })
	local chip = Kit.chip("MY STADIUM", T.lime)
	chip.LayoutOrder = 1
	chip.Parent = header
	local title = Kit.text({ Text = "", FontFace = F.display, TextSize = 46, Size = UDim2.new(1, 0, 0, 52), TextWrapped = false, LayoutOrder = 2, Parent = header })
	make("UIStroke", { Thickness = 2, Transparency = 0.5, Color = T.bg, Parent = title })
	local subtitle = Kit.text({ Text = "", TextSize = 18, TextColor3 = T.text, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 3, Parent = header })
	make("UIStroke", { Thickness = 1.5, Transparency = 0.4, Color = T.bg, Parent = subtitle })

	-- Right-hand panel with tabs
	local panel = Kit.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 24),
		Size = UDim2.new(0, 380, 1, -120),
		BackgroundTransparency = 0.12,
		Parent = root,
	})
	Kit.pad(14).Parent = panel
	local tabs = make("Frame", { Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H), BackgroundTransparency = 1, Parent = panel }, { Kit.list(Enum.FillDirection.Horizontal, 8) })
	local tabStadiums = Kit.button("STADIUMS", "primary")
	tabStadiums.Size = UDim2.new(0.5, -4, 1, 0)
	tabStadiums.Parent = tabs
	local tabCustom = Kit.button("CUSTOMISE", "dark")
	tabCustom.Size = UDim2.new(0.5, -4, 1, 0)
	tabCustom.LayoutOrder = 2
	tabCustom.Parent = tabs
	local content = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, SMALL_BUTTON_H + 12),
		Size = UDim2.new(1, 0, 1, -(SMALL_BUTTON_H + 12)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = T.line,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { Kit.list(Enum.FillDirection.Vertical, 10) })

	-- Bottom bar: back, camera, visits
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -24),
		Size = UDim2.new(1, -440, 0, BUTTON_H),
		BackgroundTransparency = 1,
		Parent = root,
	}, { Kit.list(Enum.FillDirection.Horizontal, 10) })
	local back = Kit.button("←  LOBBY", "dark")
	back.Size = UDim2.fromOffset(130, BUTTON_H)
	back.Parent = bar
	local camButton = Kit.button("WIDE VIEW", "dark")
	camButton.Size = UDim2.fromOffset(150, BUTTON_H)
	camButton.LayoutOrder = 2
	camButton.Parent = bar
	local visits = make("ScrollingFrame", {
		Size = UDim2.new(1, -300, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
		LayoutOrder = 3,
		Parent = bar,
	}, { Kit.list(Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center }) })

	local toast = Kit.text({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 24),
		Size = UDim2.fromOffset(420, 44),
		BackgroundColor3 = T.panel2,
		BackgroundTransparency = 0.05,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = F.bodyBold,
		Visible = false,
		Parent = root,
	})
	Kit.corner(14).Parent = toast

	-- Fit the screen: keep clear of Roblox's top bar, and on phones use a
	-- smaller title and a narrower panel that runs the full height.
	Responsive.watch(function()
		local compact = Responsive.compact
		local below = math.max(Responsive.topbar, 58) -- first free y under Roblox's top bar row
		local right = 24 + Responsive.topbarRight
		local panelWidth = if compact then 330 else 380
		header.Position = UDim2.fromOffset(28, below + 4)
		title.TextSize = if compact then 34 else 46
		title.Size = UDim2.new(1, 0, 0, if compact then 40 else 52)
		subtitle.TextSize = if compact then 15 else 18
		-- the panel can start in the top bar row: Roblox's buttons are on the left
		local panelTop = if compact then 10 else 24
		panel.Position = UDim2.new(1, -right, 0, panelTop)
		panel.Size = UDim2.new(0, panelWidth, 1, -(panelTop + (if compact then 10 else 96)))
		bar.Position = UDim2.new(0, 24, 1, if compact then -12 else -24)
		bar.Size = UDim2.new(1, -(panelWidth + 24 + right + 16), 0, BUTTON_H)
		toast.Position = UDim2.new(0.5, 0, 0, below + 8)
		-- lobby button: under the level bar and the event and playtime chips
		local chip = if Responsive.touch then 44 else 34
		lobbyButton.Position = UDim2.new(1, -24, 0, below + 8 + 2 * (chip + 8))
	end)
	local toastToken = 0
	local function notice(text: string)
		toastToken += 1
		local mine = toastToken
		toast.Text = text
		toast.Visible = true
		Kit.pop(toast)
		task.delay(3, function()
			if toastToken == mine then
				toast.Visible = false
			end
		end)
	end

	-- Rendering --------------------------------------------------------------------
	local function priceText(s: Stadiums.Stadium): string
		local p = prices[s.gamePassId]
		if p == nil then
			prices[s.gamePassId] = "…"
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(s.gamePassId, Enum.InfoType.GamePass)
				end)
				local robux = if ok and typeof(info) == "table" then (info :: any).PriceInRobux else nil
				prices[s.gamePassId] = if typeof(robux) == "number" then robux else "?"
				if opened and tab == "stadiums" then
					StadiumScreen._refresh()
				end
			end)
			return "…"
		end
		return tostring(p)
	end

	local function stadiumCard(s: Stadiums.Stadium, view: Stadiums.View, order: number)
		local owned = view.owned or {}
		local isTest = view.testUnlocks ~= nil and view.testUnlocks[s.id] == true
		local onShow = view.stadium == s.id
		local card = make("Frame", {
			Size = UDim2.new(1, -6, 0, 150),
			BackgroundColor3 = if onShow then T.panel2 else T.bg,
			BackgroundTransparency = 0.1,
			LayoutOrder = order,
			Parent = content,
		}, { Kit.corner(14), Kit.stroke(if onShow then T.lime else T.line, if onShow then 2 else 1, 0.2), Kit.pad(12, 14) })
		Kit.text({ Text = `{TIER_NAMES[s.tier]}  ·  {string.upper(s.capacity)}`, FontFace = F.heading, TextSize = 12, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 14), Parent = card })
		Kit.text({ Text = s.name, FontFace = F.display, TextSize = 22, Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 26), Parent = card })
		Kit.text({ Text = s.blurb, TextSize = 14, TextColor3 = T.muted, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 40), TextYAlignment = Enum.TextYAlignment.Top, Parent = card })

		local label, style, action = "", "dark", nil :: string?
		if onShow then
			label, style = "ON SHOW", "dark"
		elseif owned[s.id] then
			label, style, action = if isTest then "SHOW (STUDIO TEST)" else "PUT ON SHOW", "dark", "select"
		elseif s.gamePassId > 0 then
			label, style, action = `BUY  R$ {priceText(s)}`, "primary", "buy"
		elseif IS_STUDIO then
			label, style, action = "TEST UNLOCK (STUDIO)", "dark", "buy"
		else
			label = "COMING SOON"
		end
		local b = Kit.button(label, style :: any)
		b.AnchorPoint = Vector2.new(0, 1)
		b.Position = UDim2.fromScale(0, 1)
		b.Size = UDim2.new(1, 0, 0, SMALL_BUTTON_H)
		b.TextSize = 15
		b.Parent = card
		if action then
			b.Activated:Connect(function()
				Request:FireServer(action, s.id)
			end)
		else
			b.AutoButtonColor = false
			b.TextTransparency = 0.4
		end
	end

	local CUSTOM_LABELS: { [string]: string } = { seats = "SEATS", accent = "ACCENT LIGHTS", pitch = "PITCH", lights = "FLOODLIGHTS" }

	local function customRow(key: Stadiums.CustomKey, view: Stadiums.View, best: number, order: number)
		local choices = Stadiums.OPTIONS[key]
		local current = (view.custom :: any)[key] :: number
		local box = make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, Parent = content }, {
			Kit.list(Enum.FillDirection.Vertical, 6),
		})
		Kit.text({ Text = `{CUSTOM_LABELS[key]}  ·  {choices[current].name}`, FontFace = F.heading, TextSize = 13, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 16), Parent = box })
		local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = box }, {
			make("UIGridLayout", {
				CellSize = if choices[1].rgb then UDim2.fromOffset(SMALL_BUTTON_H, SMALL_BUTTON_H) else UDim2.fromOffset(108, SMALL_BUTTON_H - 4),
				CellPadding = UDim2.fromOffset(8, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		})
		for i, c in choices do
			local locked = c.needsTier > best
			local isColor = c.rgb ~= nil and key ~= "lights"
			local b = make("TextButton", {
				AutoButtonColor = false,
				BackgroundColor3 = if isColor then rgb(c.rgb) else T.panel2,
				Text = if isColor then (if locked then "🔒" else "") else (if locked then `🔒 {c.name}` else c.name),
				TextColor3 = if isColor then T.ink else T.text,
				FontFace = F.bodyBold,
				TextSize = 14,
				LayoutOrder = i,
				Parent = grid,
			}, {
				Kit.corner(10),
				Kit.stroke(if i == current then T.lime else T.line, if i == current then 3 else 1, if locked then 0.6 else 0),
			})
			if locked then
				b.BackgroundTransparency = 0.55
			end
			b.Activated:Connect(function()
				if locked then
					local need = Stadiums.LIST[1]
					for _, s in Stadiums.LIST do
						if s.tier == c.needsTier then
							need = s
						end
					end
					notice(`Own {need.name} or bigger to unlock {c.name}`)
					return
				end
				Request:FireServer("custom", key, i)
			end)
		end
	end

	local function renderPanel()
		Kit.clear(content)
		local view = myView
		local visiting = shown ~= nil and not shown.isMine
		tabStadiums.BackgroundColor3 = if tab == "stadiums" then T.lime else T.panel2
		tabStadiums.TextColor3 = if tab == "stadiums" then T.ink else T.text
		tabCustom.BackgroundColor3 = if tab == "custom" then T.lime else T.panel2
		tabCustom.TextColor3 = if tab == "custom" then T.ink else T.text
		if not view then
			Kit.text({ Text = "Loading your stadium…", TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 30), Parent = content })
			return
		end
		if visiting and shown then
			Kit.text({ Text = `You're visiting {shown.ownerName}'s stadium. Head home to change your own.`, TextColor3 = T.muted, TextSize = 15, Size = UDim2.new(1, -6, 0, 44), Parent = content })
		end
		if tab == "stadiums" then
			for i, s in Stadiums.LIST do
				stadiumCard(s, view, 10 + i)
			end
			Kit.text({ Text = "Robux stadiums are yours for good. Every stadium shows all your trophies.", TextColor3 = T.muted, TextSize = 13, Size = UDim2.new(1, -6, 0, 36), LayoutOrder = 99, Parent = content })
		else
			local best = Stadiums.bestTier(view.owned or {})
			for i, key in Stadiums.KEYS do
				customRow(key, view, best, 10 + i)
			end
		end
	end

	local function renderVisits()
		Kit.clear(visits)
		local view = myView
		if not view then
			return
		end
		if shown and not shown.isMine then
			local home = Kit.button("🏠  HOME", "primary")
			home.Size = UDim2.fromOffset(110, SMALL_BUTTON_H)
			home.Parent = visits
			home.Activated:Connect(function()
				Request:FireServer("home")
			end)
		end
		for i, other in view.visitable or {} do
			local isShown = shown ~= nil and shown.ownerId == other.userId
			local b = Kit.button(`VISIT {string.upper(other.name)}`, if isShown then "primary" else "ghost")
			b.AutomaticSize = Enum.AutomaticSize.X
			b.Size = UDim2.fromOffset(0, SMALL_BUTTON_H)
			b.TextSize = 14
			b.LayoutOrder = i + 1
			Kit.pad(0, 14).Parent = b
			b.Parent = visits
			b.Activated:Connect(function()
				Request:FireServer("visit", other.userId)
			end)
		end
	end

	local function renderHeader()
		local view = shown
		if not view then
			return
		end
		local info = Stadiums.byId(view.stadium) or Stadiums.LIST[1]
		local total = 0
		for _, n in view.trophies do
			total += n
		end
		chip.Text = if view.isMine then "MY STADIUM" else `VISITING {string.upper(view.ownerName)}`
		title.Text = info.name
		subtitle.Text = `{view.ownerName}'s ground  ·  {info.capacity}  ·  {total} troph{if total == 1 then "y" else "ies"} won`
	end

	local function keyOf(view: Stadiums.View): string
		local c = view.custom
		return `{view.ownerId}|{view.ownerName}|{view.stadium}|{c.seats},{c.accent},{c.pitch},{c.lights}|{table.concat(view.trophies, ",")}`
	end

	local function rebuild()
		local view = shown
		if not view or not opened then
			return
		end
		local key = keyOf(view)
		if key ~= builtKey then
			builtKey = key
			built = StadiumBuilder.build(view)
		end
	end

	function StadiumScreen._refresh()
		renderHeader()
		renderPanel()
		renderVisits()
	end

	-- Depth of field blurs the far stands; switch it off while looking round.
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local dofWasOn = false

	local function setOpen(value: boolean, keepVisit: boolean?)
		if opened == value then
			return
		end
		opened = value
		Kit.show(root, value)
		if value then
			dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
			if dof then
				dofWasOn = dof.Enabled
				dof.Enabled = false
			end
			cameraMode = "trophies"
			snapCamera = true
			camButton.Text = "WIDE VIEW"
			if not keepVisit and myView and (not shown or not shown.isMine) then
				Request:FireServer("home")
			end
			rebuild()
			StadiumScreen._refresh()
		else
			if dof then
				dof.Enabled = dofWasOn
			end
			StadiumBuilder.clear()
			built = nil
			builtKey = ""
		end
		onOpenChanged()
	end

	ViewEvent.OnClientEvent:Connect(function(view: Stadiums.View)
		if view.isMine then
			myView = view
		end
		-- a visit only replaces the screen if we're looking at that person
		if view.isMine or view.open or (shown and shown.ownerId == view.ownerId) or (shown and shown.isMine) then
			shown = view
		end
		if view.open and not opened then
			setOpen(true, true) -- builds and renders
		elseif opened then
			rebuild()
			StadiumScreen._refresh()
		end
	end)
	NoticeEvent.OnClientEvent:Connect(function(text: string)
		if opened and typeof(text) == "string" then
			notice(text)
		end
	end)

	lobbyButton.Activated:Connect(function()
		setOpen(true)
	end)
	back.Activated:Connect(function()
		setOpen(false)
	end)
	camButton.Activated:Connect(function()
		cameraMode = if cameraMode == "trophies" then "wide" else "trophies"
		camButton.Text = if cameraMode == "trophies" then "WIDE VIEW" else "TROPHY VIEW"
	end)
	tabStadiums.Activated:Connect(function()
		tab = "stadiums"
		renderPanel()
	end)
	tabCustom.Activated:Connect(function()
		tab = "custom"
		renderPanel()
	end)

	local function updateCamera(camera: Camera, dt: number)
		clock += dt
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 55
		local b = built
		if not b then
			camera.CFrame = StadiumBuilder.ORIGIN * CFrame.new(0, 40, -90)
			return
		end
		-- turn the trophies on their turntables
		for _, spinner in b.spinners do
			if spinner.Parent then
				spinner:PivotTo(spinner:GetPivot() * CFrame.Angles(0, dt * 0.6, 0))
			end
		end
		-- party floodlights
		local view = shown
		if view and Stadiums.OPTIONS.lights[view.custom.lights].name == "Party" then
			local color = Color3.fromHSV((clock * 0.15) % 1, 0.75, 1)
			for _, light in b.partyLights do
				light.Color = color
			end
			for _, p in b.partyParts do
				p.Color = color
			end
		end
		local target: CFrame
		if cameraMode == "trophies" then
			local a = math.sin(clock * 0.18) * 0.55
			local pos = b.focus + Vector3.new(math.sin(a) * 26, 6 + math.sin(clock * 0.11) * 1.5, -math.cos(a) * 26)
			target = CFrame.lookAt(pos, b.focus + Vector3.new(0, 1, 0))
		else
			local a = clock * 0.05
			local centre = StadiumBuilder.ORIGIN.Position
			local pos = centre + Vector3.new(math.sin(a) * b.radius, b.height, -math.cos(a) * b.radius * 0.8)
			target = CFrame.lookAt(pos, centre + Vector3.new(0, 4, 0))
		end
		camera.CFrame = if snapCamera then target else camera.CFrame:Lerp(target, math.min(1, dt * 3))
		snapCamera = false
	end

	return {
		root = root,
		lobbyButton = lobbyButton,
		isOpen = function()
			return opened
		end,
		open = function()
			setOpen(true)
		end,
		close = function()
			setOpen(false)
		end,
		updateCamera = updateCamera,
	}
end

return StadiumScreen
