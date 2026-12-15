--!strict
--[[
	Fillion player screen.

	Shows what the server says and sends two things back: answers you type,
	and button presses (solo / online / leave). It never decides whether an
	answer is right; the server does that.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local UI = require(script.Parent.UI)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local StateEvent = remotes:WaitForChild("State") :: RemoteEvent
local ResultEvent = remotes:WaitForChild("AnswerResult") :: RemoteEvent
local FeedEvent = remotes:WaitForChild("Feed") :: RemoteEvent
local SubmitEvent = remotes:WaitForChild("Submit") :: RemoteEvent
local RequestEvent = remotes:WaitForChild("Request") :: RemoteEvent

local refs = UI.build(player:WaitForChild("PlayerGui"))
local C = UI.Colors

local state: Types.State = { phase = "lobby", round = 0, question = 0, questionsPerRound = Config.QUESTIONS_PER_ROUND, rows = {} }
local phaseLength = 1 -- seconds the current phase lasts, for the timer bar
local feedCount = 0

-- Camera: slow drift above the floodlit pitch ---------------------------------
local camera = Workspace.CurrentCamera
local angle = 0
RunService.RenderStepped:Connect(function(dt)
	camera.CameraType = Enum.CameraType.Scriptable
	angle += dt * 0.02
	local pos = Vector3.new(math.sin(angle) * 80, 38, math.cos(angle) * 80)
	camera.CFrame = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
end)

-- Helpers ---------------------------------------------------------------------
local function pop(inst: GuiObject)
	local scale = inst:FindFirstChildOfClass("UIScale") or UI.make("UIScale", { Parent = inst })
	scale.Scale = 0.94
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function showFeedback(message: string, color: Color3)
	refs.feedback.Text = message
	refs.feedback.TextColor3 = color
	pop(refs.feedback)
end

local function clearChildren(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function renderTable()
	clearChildren(refs.tableList)
	for i, row in state.rows do
		local r = UI.tableRow(i, row.name, row.score, row.wins, row.userId == player.UserId, row.isWinner == true)
		r.Parent = refs.tableList
	end
end

local function statusText(): string
	local s = state
	local label = if s.mode == "solo" then "SOLO" else "ONLINE"
	if s.phase == "waiting" then
		return label .. " · WAITING"
	elseif s.phase == "countdown" then
		return `{label} · ROUND {s.round}`
	elseif s.phase == "roundEnd" then
		return `{label} · ROUND {s.round} · FULL TIME`
	end
	return `{label} · ROUND {s.round} · Q {s.question}/{s.questionsPerRound}`
end

local function render()
	local s = state
	local inLobby = s.phase == "lobby"
	refs.lobby.Visible = inLobby
	refs.hud.Visible = not inLobby
	if inLobby then
		return
	end

	refs.statusPill.Text = statusText()
	renderTable()

	local showQuestion = s.phase == "question" or s.phase == "reveal"
	refs.questionCard.Visible = showQuestion
	refs.overlay.Visible = not showQuestion
	refs.overlayButton.Visible = false

	if showQuestion then
		refs.prompt.Text = s.prompt or ""
		local mine = s.mine or {}
		if s.phase == "question" then
			refs.subPrompt.Text = `{s.answersPossible or 0} players in our list fit`
			refs.input.TextEditable = true
			refs.goButton.Visible = true
		else
			refs.input.TextEditable = false
			refs.goButton.Visible = false
			local examples = s.examples or {}
			refs.subPrompt.Text = if #examples > 0 then "You could also have said: " .. table.concat(examples, ", ") else "Every answer was found!"
			showFeedback(if #mine > 0 then `Time! You got {#mine}` else "Time!", C.warn)
		end
		refs.mine.Text = if #mine > 0 then "✓ " .. table.concat(mine, "   ✓ ") else ""
	elseif s.phase == "waiting" then
		refs.overlayTitle.Text = "WAITING FOR PLAYERS"
		local needed = s.needed or 1
		refs.overlayBody.Text = `Need {needed} more player{if needed == 1 then "" else "s"} to kick off. Invite a friend, or play solo while you wait.`
		refs.overlayButton.Visible = true
	elseif s.phase == "countdown" then
		refs.overlayTitle.Text = `ROUND {s.round}`
		refs.overlayBody.Text = `{s.questionsPerRound} clues. Name as many players as you can.\nTop of the table wins the round.`
	elseif s.phase == "roundEnd" then
		local winners = s.winners or {}
		if s.mode == "solo" then
			local myScore = if s.rows[1] then s.rows[1].score else 0
			refs.overlayTitle.Text = `FULL TIME: {myScore}`
			refs.overlayBody.Text = `Your best this session: {s.best or myScore}.\nNext round starts soon.`
		elseif #winners == 0 then
			refs.overlayTitle.Text = "FULL TIME"
			refs.overlayBody.Text = "Nobody scored this round. Next round starts soon."
		else
			refs.overlayTitle.Text = if #winners == 1 then `{winners[1]} WINS!` else "SHARED WIN!"
			refs.overlayBody.Text = `{table.concat(winners, " & ")} topped the table and {if #winners == 1 then "gets" else "each get"} 1 point.\nNext round starts soon.`
		end
	end
end

-- Server -> screen ------------------------------------------------------------
StateEvent.OnClientEvent:Connect(function(newState: Types.State)
	local old = state
	state = newState
	phaseLength = math.max(1, newState.duration or 1)
	-- New question: clear the box and the feed, put the cursor in the box.
	if newState.phase == "question" and (old.phase ~= "question" or old.question ~= newState.question) then
		refs.input.Text = ""
		refs.feedback.Text = ""
		clearChildren(refs.feedList)
		pop(refs.questionCard)
		task.defer(function()
			refs.input:CaptureFocus()
		end)
	end
	render()
end)

ResultEvent.OnClientEvent:Connect(function(result: Types.AnswerResult)
	if result.verdict == "correct" then
		showFeedback(`✓ {result.text}  +{result.points or 1}`, C.good)
	elseif result.verdict == "taken" or result.verdict == "repeat" or result.verdict == "slow" or result.verdict == "closed" then
		showFeedback(result.text, C.warn)
	else
		showFeedback(result.text, C.bad)
	end
end)

FeedEvent.OnClientEvent:Connect(function(item: Types.FeedItem)
	feedCount += 1
	local row = UI.feedRow(feedCount, item.who, item.name, item.userId == player.UserId)
	row.Parent = refs.feedList
	-- keep the newest 8
	local rows: { GuiObject } = {}
	for _, child in refs.feedList:GetChildren() do
		if child:IsA("GuiObject") then
			table.insert(rows, child)
		end
	end
	table.sort(rows, function(a: GuiObject, b: GuiObject): boolean
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #rows - 8 do
		rows[i]:Destroy()
	end
end)

-- Screen -> server ------------------------------------------------------------
local function submit()
	local typed = refs.input.Text
	typed = string.match(typed, "^%s*(.-)%s*$") or ""
	if typed ~= "" and state.phase == "question" then
		SubmitEvent:FireServer(string.sub(typed, 1, Config.MAX_ANSWER_LENGTH * 4))
	end
	refs.input.Text = ""
end

refs.input.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		submit()
		if state.phase == "question" then
			task.defer(function()
				refs.input:CaptureFocus()
			end)
		end
	end
end)
refs.goButton.Activated:Connect(submit)

refs.soloButton.Activated:Connect(function()
	RequestEvent:FireServer("solo")
end)
refs.onlineButton.Activated:Connect(function()
	RequestEvent:FireServer("online")
end)
refs.overlayButton.Activated:Connect(function()
	RequestEvent:FireServer("solo")
end)
refs.leaveButton.Activated:Connect(function()
	RequestEvent:FireServer("leave")
end)

-- Timer -----------------------------------------------------------------------
RunService.Heartbeat:Connect(function()
	local endsAt = state.endsAt
	if not endsAt or state.phase == "lobby" then
		refs.timerText.Text = ""
		refs.timerFill.Size = UDim2.fromScale(0, 1)
		return
	end
	local left = math.max(0, endsAt - Workspace:GetServerTimeNow())
	refs.timerText.Text = tostring(math.ceil(left))
	refs.timerText.TextColor3 = if left <= 5 and state.phase == "question" then C.bad else C.text
	refs.timerFill.Size = UDim2.fromScale(math.clamp(left / phaseLength, 0, 1), 1)
	if state.phase == "countdown" then
		refs.overlayTitle.Text = `ROUND {state.round} IN {math.ceil(left)}`
	end
end)

render()
