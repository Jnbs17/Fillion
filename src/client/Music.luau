--!strict
--[[
	Music: background music and the small on/off button in the bottom-left
	corner.

	Plays Config.MUSIC.TRACKS in a shuffled loop with a soft fade between
	tracks, and turns itself down while a clue is open. The on/off choice is
	saved on the server (see server/PlayerPrefs.luau) so it's remembered next
	time; the button sits in its own screen layer inside the device's safe
	area so it stays clear of the rest of the UI on phones.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Music = {}

local player = Players.LocalPlayer
local settings = Config.MUSIC
local on = true
local targetVolume = settings.VOLUME
local sound: Sound = make("Sound", { Name = "FillionMusic", Volume = 0, Looped = false, Parent = SoundService })

local order: { string } = {}
local position = 0

local function shuffle()
	order = table.clone(settings.TRACKS)
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	position = 0
end

local function fadeTo(volume: number, seconds: number)
	TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = volume }):Play()
end

local function playNext()
	if #settings.TRACKS == 0 then
		return
	end
	position += 1
	if position > #order then
		shuffle()
		position = 1
	end
	sound.SoundId = order[position]
	sound.TimePosition = 0
	sound.Volume = 0
	sound:Play()
	if on then
		fadeTo(targetVolume, 2)
	end
end

sound.Ended:Connect(playNext)
-- A track that fails to load (removed from the library) is skipped.
task.spawn(function()
	while true do
		task.wait(5)
		if on and not sound.IsPlaying and not sound.IsLoaded then
			playNext()
		end
	end
end)

local function apply()
	if on then
		if not sound.IsPlaying then
			playNext()
		else
			fadeTo(targetVolume, 0.6)
		end
	else
		fadeTo(0, 0.4)
	end
end

-- Quieter while a clue is open.
function Music.setPhase(phase: string)
	targetVolume = if phase == "question" then settings.QUIET_VOLUME else settings.VOLUME
	if on then
		fadeTo(targetVolume, 0.8)
	end
end

function Music.start()
	local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
	local SetMusic = remotes:WaitForChild("SetMusic") :: RemoteEvent

	-- own layer, inside the safe area, above the game screens
	local gui = make("ScreenGui", {
		Name = "FillionMusic",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 20,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local button = make("TextButton", {
		Name = "MusicToggle",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Text = "",
		Parent = gui,
	}, { Kit.corner(), Kit.stroke(T.line, 1, 0.85), Kit.sheen() })
	local icon = Kit.text({
		Text = "♪",
		FontFace = F.display,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = button,
	})
	local slash = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 3, 0.62, 0),
		Rotation = 45,
		BackgroundColor3 = T.bad,
		BorderSizePixel = 0,
		Visible = false,
		Parent = button,
	}, { Kit.corner() })
	local tip = Kit.text({
		Text = "",
		FontFace = F.bodyBold,
		TextSize = 13,
		TextColor3 = T.muted,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, 10, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		TextWrapped = false,
		Visible = false,
		Parent = button,
	})

	local function refresh()
		icon.TextColor3 = if on then T.lime else T.muted
		slash.Visible = not on
		tip.Text = if on then "Music on" else "Music off"
	end

	button.MouseEnter:Connect(function()
		tip.Visible = true
	end)
	button.MouseLeave:Connect(function()
		tip.Visible = false
	end)
	button.Activated:Connect(function()
		on = not on
		refresh()
		apply()
		Kit.pop(button, 0.85)
		SetMusic:FireServer(on)
	end)

	-- the saved choice arrives as an attribute from the server
	local function fromServer()
		local saved = player:GetAttribute("MusicOn")
		if typeof(saved) == "boolean" and saved ~= on then
			on = saved
			refresh()
			apply()
		end
	end
	player:GetAttributeChangedSignal("MusicOn"):Connect(fromServer)

	shuffle()
	refresh()
	fromServer()
	if on then
		playNext()
	end
end

return Music
