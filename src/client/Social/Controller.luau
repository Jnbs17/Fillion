--!strict
--[[
	Social on the player's screen.

	* lobby: PARTY, DUEL and "?" (How to play) buttons under the mode buttons
	* the Party / Duel / Invite panel (Panel.luau)
	* pop-ups for party invites, duel challenges and "your friend is in
	  another server", with Accept / Decline and a countdown
	* the tutorial (Tutorial.luau): opens by itself the first time
	* "Invite friends": Roblox's own invite prompt

	Everything here only shows things and sends button presses. The server
	decides (Social/Service.luau).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Types = require(Shared.Types)
local STypes = require(Shared.Social.Types)
local Kit = require(script.Parent.Parent.Kit)
local Responsive = require(script.Parent.Parent.Responsive)
local Panel = require(script.Parent.Panel)
local Tutorial = require(script.Parent.Tutorial)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Controller = {}

export type Context = {
	gui: ScreenGui,
	lobbyRoot: GuiObject,
	toast: (title: string, color: Color3?, body: string?) -> (),
}

function Controller.start(ctx: Context)
	local player = Players.LocalPlayer
	local gui = ctx.gui
	local toast = ctx.toast

	local social = ReplicatedStorage:WaitForChild("FillionSocial")
	local ViewEvent = social:WaitForChild("View") :: RemoteEvent
	local PromptEvent = social:WaitForChild("Prompt") :: RemoteEvent
	local CallFunction = social:WaitForChild("Call") :: RemoteFunction
	local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
	local StateEvent = remotes:WaitForChild("State") :: RemoteEvent
	local RequestEvent = remotes:WaitForChild("Request") :: RemoteEvent

	local view: STypes.View? = nil
	local phase: Types.Phase = "lobby"

	local function call(action: string, a: any?, b: any?): Panel.Reply
		local ok, result = pcall(function()
			return CallFunction:InvokeServer(action, a, b)
		end)
		if ok and typeof(result) == "table" then
			return result :: Panel.Reply
		end
		return { ok = false, message = "Couldn't reach the server" }
	end

	local function act(action: string, a: any?, b: any?)
		task.spawn(function()
			local reply = call(action, a, b)
			if reply.message then
				toast(reply.message, if reply.ok then T.good else T.warn)
			end
		end)
	end

	-- Roblox's invite prompt. The launch data only says which pop-up to show
	-- your friend; rewards come from Roblox's own record of who invited whom.
	local function inviteFriends(kind: "party" | "duel")
		task.spawn(function()
			local ok, canSend = pcall(function()
				return SocialService:CanSendGameInviteAsync(player)
			end)
			if not ok or not canSend then
				toast("Invites aren't available here", T.warn, "Try in the live game on the Roblox app.")
				return
			end
			local options = Instance.new("ExperienceInviteOptions")
			options.PromptMessage = if kind == "duel" then "Challenge a friend to a Fillion duel!" else "Invite friends to play Fillion with you!"
			options.LaunchData = HttpService:JSONEncode({ k = kind })
			local shown = pcall(function()
				SocialService:PromptGameInvite(player, options)
			end)
			if not shown then
				toast("Couldn't open the invite prompt", T.warn)
			end
		end)
	end

	-- Panel and tutorial --------------------------------------------------------------
	local panel = Panel.build(gui, {
		call = call,
		toast = function(text, color)
			toast(text, color)
		end,
		inviteFriends = inviteFriends,
		userId = player.UserId,
	})

	local tutorialShownThisVisit = false
	local tutorial = Tutorial.build(gui, {
		finished = function()
			act("tutorialDone")
		end,
		practice = function()
			RequestEvent:FireServer("solo")
		end,
	})

	-- Lobby buttons ---------------------------------------------------------------------
	local partyButton: TextButton? = nil
	local duelButton: TextButton? = nil
	local column = ctx.lobbyRoot:FindFirstChild("Column")
	if column and column:IsA("Frame") then
		local row = make("Frame", { Name = "Social", Size = UDim2.new(1, 0, 0, if Responsive.touch then 56 else 48), BackgroundTransparency = 1, LayoutOrder = 7, Parent = column }, {
			Kit.list(Enum.FillDirection.Horizontal, 10),
		})
		local function socialButton(text: string, order: number, width: UDim, onClick: () -> ()): TextButton
			local b = Kit.button(text, "dark")
			b.Size = UDim2.new(width, UDim.new(1, 0))
			b.TextSize = 16
			b.LayoutOrder = order
			b.Parent = row
			b.Activated:Connect(function()
				onClick()
			end)
			return b
		end
		partyButton = socialButton("👥  PARTY", 1, UDim.new(0.5, -10), function()
			panel.open("party")
		end)
		duelButton = socialButton("⚔️  DUEL", 2, UDim.new(0.5, -10), function()
			panel.open("duel")
		end)
		local helpButton = socialButton("?", 3, UDim.new(0, 48), function()
			tutorial.open()
		end)
		helpButton.FontFace = F.display
		helpButton.TextSize = 20
		Responsive.watch(function()
			local h = if Responsive.touch then 56 else 48
			row.Size = UDim2.new(1, 0, 0, h)
			helpButton.Size = UDim2.fromOffset(h, h)
			local each = UDim.new(0.5, -math.floor((h + 20) / 2))
			if partyButton and duelButton then
				partyButton.Size = UDim2.new(each, UDim.new(1, 0))
				duelButton.Size = UDim2.new(each, UDim.new(1, 0))
			end
		end)
	end

	-- Pop-ups: invites, challenges, friend elsewhere ---------------------------------------
	local layer = make("Frame", { Name = "SocialPopups", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 45, Parent = gui })
	Responsive.fit(layer)
	local stack = make("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.fromOffset(380, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = layer,
	}, { Kit.list(Enum.FillDirection.Vertical, 10, { VerticalAlignment = Enum.VerticalAlignment.Bottom }) })
	Responsive.watch(function()
		-- bottom right, clear of the answer box on phones
		stack.Size = UDim2.fromOffset(if Responsive.compact then 340 else 380, 0)
		stack.AnchorPoint = if Responsive.compact then Vector2.new(1, 0) else Vector2.new(1, 1)
		stack.Position = if Responsive.compact then UDim2.new(1, -12, 0, Responsive.topbar + 6) else UDim2.new(1, -20, 1, -20)
	end)
	local popupCount = 0
	local openPopups: { [string]: Frame } = {}

	local function showPrompt(p: STypes.Prompt)
		local key = `{p.kind}:{p.fromId}`
		local existing = openPopups[key]
		if existing then
			existing:Destroy()
		end
		popupCount += 1
		local accent = if p.kind == "duel" then T.warn elseif p.kind == "party" then T.violet else T.mint
		local box = make("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = T.glass,
			BackgroundTransparency = 0.05,
			BorderSizePixel = 0,
			LayoutOrder = popupCount,
			Parent = stack,
		}, { Kit.corner(20), Kit.stroke(accent, 1.5, 0.2), Kit.pad(14), Kit.list(Enum.FillDirection.Vertical, 10) })
		openPopups[key] = box
		local top = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = 1, Parent = box })
		local av = Kit.avatar(p.fromId, p.fromName, 48, accent)
		av.Parent = top
		local title = if p.kind == "duel" then `{p.fromName} challenges you!` elseif p.kind == "party" then `{p.fromName} invited you` else `{p.fromName} is in another server`
		local sub = if p.kind == "duel" then "1v1 duel · one round" elseif p.kind == "party" then "Join their party?" else "Hop over and play together?"
		Kit.text({ Text = title, FontFace = F.heading, TextSize = 17, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(60, 2), Size = UDim2.new(1, -60, 0, 22), Parent = top })
		Kit.text({ Text = sub, TextSize = 14, TextColor3 = T.muted, Position = UDim2.fromOffset(60, 26), Size = UDim2.new(1, -60, 0, 18), Parent = top })

		local timer: Frame? = nil
		if p.expiresAt then
			local track = make("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = T.edge, BorderSizePixel = 0, LayoutOrder = 2, Parent = box }, { Kit.corner() })
			timer = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = accent, BorderSizePixel = 0, Parent = track }, { Kit.corner() })
		end
		local buttons = make("Frame", { Size = UDim2.new(1, 0, 0, if Responsive.touch then 48 else 40), BackgroundTransparency = 1, LayoutOrder = 3, Parent = box }, {
			Kit.list(Enum.FillDirection.Horizontal, 10),
		})
		local function dismiss()
			if openPopups[key] == box then
				openPopups[key] = nil
			end
			if box.Parent then
				Kit.tween(box, 0.2, { BackgroundTransparency = 1 })
				task.delay(0.2, function()
					box:Destroy()
				end)
			end
		end
		local no = Kit.button(if p.kind == "follow" then "Stay here" else "Decline", "dark")
		no.Size = UDim2.new(0.5, -5, 1, 0)
		no.TextSize = 15
		no.LayoutOrder = 1
		no.Parent = buttons
		local yes = Kit.button(if p.kind == "duel" then "⚔️  Accept" elseif p.kind == "party" then "Join" else "Join them", "primary")
		yes.Size = UDim2.new(0.5, -5, 1, 0)
		yes.TextSize = 15
		yes.LayoutOrder = 2
		yes.Parent = buttons
		no.Activated:Connect(function()
			dismiss()
			if p.kind ~= "follow" then
				act("answer", p.fromId, { kind = p.kind, accept = false })
			end
		end)
		yes.Activated:Connect(function()
			dismiss()
			if p.kind == "follow" then
				act("follow")
			else
				act("answer", p.fromId, { kind = p.kind, accept = true })
			end
		end)
		Kit.pop(box, 0.85)
		Kit.sound("go")

		-- count down, then go away by itself
		local expiresAt = p.expiresAt
		local left = if expiresAt then expiresAt - Workspace:GetServerTimeNow() else 30
		if timer and left > 0 then
			Kit.tween(timer, left, { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Linear)
		end
		task.delay(math.max(1, left), dismiss)
	end

	PromptEvent.OnClientEvent:Connect(function(p: STypes.Prompt)
		if typeof(p) == "table" then
			showPrompt(p)
		end
	end)

	-- Server -> screen -------------------------------------------------------------------
	local function maybeTutorial()
		local v = view
		if v and v.loaded and not v.tutorialDone and phase == "lobby" and not tutorialShownThisVisit and not tutorial.isOpen() then
			tutorialShownThisVisit = true
			tutorial.open()
		end
	end

	ViewEvent.OnClientEvent:Connect(function(v: STypes.View)
		view = v
		panel.update(v)
		local pb, db = partyButton, duelButton
		if pb then
			local partyInvites, duelInvites = 0, 0
			for _, inv in v.invites do
				if inv.kind == "party" then
					partyInvites += 1
				else
					duelInvites += 1
				end
			end
			pb.Text = if v.party
				then `👥  PARTY ({#v.party.members})`
				elseif partyInvites > 0 then `👥  PARTY  •  {partyInvites} invite{if partyInvites == 1 then "" else "s"}`
				else "👥  PARTY"
			if db then
				db.Text = if v.duel.searching then "🔎  SEARCHING…" elseif duelInvites > 0 then `⚔️  DUEL  •  {duelInvites}` else "⚔️  DUEL"
			end
		end
		maybeTutorial()
	end)

	StateEvent.OnClientEvent:Connect(function(s: Types.State)
		phase = s.phase
		if s.phase ~= "lobby" and panel.isOpen() then
			panel.close()
		end
		maybeTutorial()
	end)

	-- Ask for our view until the save has loaded.
	task.spawn(function()
		for _ = 1, 20 do
			local v = view
			if v and v.loaded then
				return
			end
			call("view")
			task.wait(2)
		end
	end)
end

return Controller
