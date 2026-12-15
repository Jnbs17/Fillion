--!strict
--[[
	Fillion player screen.

	Shows what the server says and sends two things back: the answer you
	type, and button presses (solo / online / leave). It never decides
	whether an answer is right; the server does that.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Responsive = require(script.Parent.Responsive)
local Kit = require(script.Parent.Kit)
local Lobby = require(script.Parent.Lobby)
local Hud = require(script.Parent.Hud)
local StadiumScreen = require(script.Parent.StadiumScreen)
local Music = require(script.Parent.Music)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local StateEvent = remotes:WaitForChild("State") :: RemoteEvent
local ResultEvent = remotes:WaitForChild("AnswerResult") :: RemoteEvent
local SubmitEvent = remotes:WaitForChild("Submit") :: RemoteEvent
local RequestEvent = remotes:WaitForChild("Request") :: RemoteEvent

-- Hide Roblox's backpack and health bar so the quiz has the whole screen.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

-- Phones and tablets stay in landscape (the screens are built for it).
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

-- The whole screen, notches included: Responsive keeps content inside the
-- safe area with padding, and lets backgrounds reach the edges.
local gui = Kit.make("ScreenGui", {
	Name = "Fillion",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})
gui.ScreenInsets = Enum.ScreenInsets.None
gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
Responsive.init(gui)
local lobby = Lobby.build(gui)
local hud = Hud.build(gui)

-- Levels, streaks, the Hub, shop, helpers and cosmetics (Progression/Controller.luau),
-- then the tutorial, parties, duels and invites (Social/Controller.luau)
task.spawn(function()
	local progression = require(script.Parent.Progression.Controller).start({ gui = gui, lobbyRoot = lobby.root, hudRoot = hud.root })
	require(script.Parent.Social.Controller).start({ gui = gui, lobbyRoot = lobby.root, toast = progression.toast })
end)

local state: Types.State = { phase = "lobby", round = 0, question = 0, questionsPerRound = Config.QUESTIONS_PER_ROUND, rows = {} }

-- Your own stadium (opened from the lobby). Declared before the camera so it can take over.
local showScreen: (Types.Phase) -> ()
local stadium = StadiumScreen.build(gui, remotes, function()
	showScreen(state.phase)
end)

-- Camera: slow drift around the floodlit stadium ------------------------------
local camera = Workspace.CurrentCamera
local angle = 0.6
RunService.RenderStepped:Connect(function(dt)
	if stadium.isOpen() then
		stadium.updateCamera(camera, dt)
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	angle += dt * 0.025
	local pos = Vector3.new(math.sin(angle) * 52, 24 + math.sin(angle * 0.7) * 3, math.cos(angle) * 40)
	camera.CFrame = CFrame.lookAt(pos, Vector3.new(0, 1, 0))
	camera.FieldOfView = 60
end)

-- Lobby stats -------------------------------------------------------------------
local function statValue(name: string): number
	local folder = player:FindFirstChild("leaderstats")
	local v = folder and folder:FindFirstChild(name)
	return if v and v:IsA("IntValue") then v.Value else 0
end

local function renderLobbyStats()
	local count = #Players:GetPlayers()
	lobby.onlineCount.Text = `{count} player{if count == 1 then "" else "s"} in this server. Top the table to win the round.`
	lobby.stats.Text = `Round wins  <font color="#D4FF3A"><b>{statValue("Wins")}</b></font>        Solo best  <font color="#D4FF3A"><b>{statValue("Solo Best")}</b></font>`
end
Players.PlayerAdded:Connect(renderLobbyStats)
Players.PlayerRemoving:Connect(function()
	task.defer(renderLobbyStats)
end)

-- Server -> screen ------------------------------------------------------------
function showScreen(phase: Types.Phase)
	local inLobby = phase == "lobby"
	if not inLobby and stadium.isOpen() then
		stadium.close() -- a round is starting: leave the stadium
		return -- close() calls showScreen again
	end
	local inStadium = stadium.isOpen()
	Kit.show(lobby.root, inLobby and not inStadium)
	Kit.show(hud.root, not inLobby)
	stadium.lobbyButton.Visible = inLobby and not inStadium
	if inLobby then
		renderLobbyStats()
	end
end

-- How much to blur the stadium behind each screen.
local BLUR: { [string]: number } = {
	lobby = 18,
	waiting = 16,
	countdown = 12,
	question = 8,
	reveal = 20,
	standings = 20,
	roundEnd = 20,
}

task.spawn(Music.start)

StateEvent.OnClientEvent:Connect(function(newState: Types.State)
	local previous = state
	state = newState
	showScreen(newState.phase)
	Kit.setBlur(BLUR[newState.phase] or 10)
	Music.setPhase(newState.phase)
	if newState.phase ~= "lobby" then
		hud.render(newState, player.UserId, previous)
	end
end)

ResultEvent.OnClientEvent:Connect(function(result: Types.AnswerResult)
	hud.onResult(result)
end)

-- Screen -> server ------------------------------------------------------------
local function submit()
	local typed = string.match(hud.input.Text, "^%s*(.-)%s*$") or ""
	if typed ~= "" and state.phase == "question" and not state.myAnswer then
		SubmitEvent:FireServer(string.sub(typed, 1, Config.MAX_ANSWER_LENGTH * 4))
	end
end

hud.input.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submit()
	end
end)
hud.lockButton.Activated:Connect(submit)

lobby.solo.Activated:Connect(function()
	RequestEvent:FireServer("solo")
end)
lobby.online.Activated:Connect(function()
	RequestEvent:FireServer("online")
end)
hud.soloInstead.Activated:Connect(function()
	RequestEvent:FireServer("solo")
end)
hud.leave.Activated:Connect(function()
	RequestEvent:FireServer("leave")
end)

RunService.Heartbeat:Connect(function()
	hud.tick()
end)

showScreen("lobby")
Kit.setBlur(BLUR.lobby)
renderLobbyStats()
