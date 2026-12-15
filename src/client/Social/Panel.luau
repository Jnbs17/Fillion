--!strict
--[[
	Panel: the Party, Duel and Invite screen, opened from the lobby.

	  Party   your party (or make one), invites waiting for you, people in
	          this server to invite, and "Invite friends" (Roblox's prompt)
	  Duel    your duel record, "Find an opponent", and people to challenge
	  Invite  invite rewards: what you and your friend get, and milestones

	Like the Hub, it only shows things and sends button presses; the server
	checks everything (Social/Service.luau).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local STypes = require(ReplicatedStorage.Shared.Social.Types)
local SocialSettings = require(ReplicatedStorage.Shared.Social.Settings)
local Kit = require(script.Parent.Parent.Kit)
local Responsive = require(script.Parent.Parent.Responsive)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Panel = {}

export type Reply = { ok: boolean, message: string? }

export type Deps = {
	call: (action: string, a: any?, b: any?) -> Reply,
	toast: (text: string, color: Color3?) -> (),
	inviteFriends: (kind: "party" | "duel") -> (),
	userId: number,
}

export type Panel = {
	root: CanvasGroup,
	open: (tab: string?) -> (),
	close: () -> (),
	update: (view: STypes.View) -> (),
	isOpen: () -> boolean,
}

local TABS = {
	{ id = "party", label = "👥  Party" },
	{ id = "duel", label = "⚔️  Duel" },
	{ id = "invite", label = "🎁  Invite friends" },
}

local BUTTON_H = if Responsive.touch then 48 else 40
local ROW_H = if Responsive.touch then 60 else 52

-- Small UI helpers (same look as the Hub) ------------------------------------------
local function label(parent: Instance, text: string, size: number, color: Color3?, font: Font?, order: number?): TextLabel
	return Kit.text({
		Text = text,
		TextSize = size,
		TextColor3 = color or T.text,
		FontFace = font or F.body,
		RichText = true,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order or 0,
		Parent = parent,
	})
end

local function card(parent: Instance, order: number, accent: Color3?): Frame
	return make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.panel2,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(18), Kit.stroke(accent or T.line, 1, if accent then 0.5 else 0.9), Kit.pad(16), Kit.list(Enum.FillDirection.Vertical, 10) })
end

local function buttonRow(parent: Instance, order: number): Frame
	return make("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.list(Enum.FillDirection.Horizontal, 10, { VerticalAlignment = Enum.VerticalAlignment.Center, Wraps = true }) })
end

local function pill(parent: Instance, text: string, style: "primary" | "ghost" | "dark", width: number, order: number, onClick: () -> ()): TextButton
	local b = Kit.button(text, style)
	b.Size = UDim2.fromOffset(width, BUTTON_H)
	b.TextSize = 15
	b.LayoutOrder = order
	b.Parent = parent
	b.Activated:Connect(function()
		onClick()
	end)
	return b
end

-- One person: avatar, name, tags, and buttons on the right.
local function personRow(parent: Instance, order: number, p: STypes.Person, tags: string?): Frame
	local r = make("Frame", {
		Size = UDim2.new(1, 0, 0, ROW_H),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		LayoutOrder = order,
		Parent = parent,
	}, { Kit.corner(14), Kit.pad(0, 10) })
	local av = Kit.avatar(p.userId, p.name, ROW_H - 16, if p.friend then T.mint else nil)
	av.AnchorPoint = Vector2.new(0, 0.5)
	av.Position = UDim2.fromScale(0, 0.5)
	av.Parent = r
	local textX = ROW_H - 4
	Kit.text({ Text = p.name, FontFace = F.bodyBold, TextSize = 17, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.new(0, textX, 0.5, -19), Size = UDim2.new(0.5, -textX, 0, 20), Parent = r })
	local sub = tags or ""
	if p.friend then
		sub = "Friend" .. (if sub ~= "" then "  ·  " .. sub else "")
	end
	if p.busy then
		sub = sub .. (if sub ~= "" then "  ·  " else "") .. p.busy
	end
	Kit.text({ Text = if sub ~= "" then sub else "In this server", TextSize = 13, TextColor3 = if p.friend then T.mint else T.muted, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.new(0, textX, 0.5, 2), Size = UDim2.new(0.5, -textX, 0, 16), Parent = r })
	make("Frame", {
		Name = "Buttons",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(0.5, 0, 1, -10),
		BackgroundTransparency = 1,
		Parent = r,
	}, { Kit.list(Enum.FillDirection.Horizontal, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }) })
	return r
end

local function rowButton(r: Frame, text: string, style: "primary" | "ghost" | "dark", width: number, order: number, onClick: () -> ()): TextButton
	local holder = r:FindFirstChild("Buttons") :: Frame
	local b = Kit.button(text, style)
	b.Size = UDim2.new(0, width, 1, 0)
	b.TextSize = 15
	b.LayoutOrder = order
	b.Parent = holder
	b.Activated:Connect(function()
		onClick()
	end)
	return b
end

-- Build ----------------------------------------------------------------------------------
function Panel.build(parent: Instance, deps: Deps): Panel
	local root = make("CanvasGroup", {
		Name = "SocialPanel",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	})
	Responsive.fit(root)
	local dim = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = T.bg,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = root,
	})
	Responsive.bleed(dim)
	local panel = Kit.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.88),
		BackgroundTransparency = 0.08,
		Parent = root,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(820, 680), Parent = panel })
	panel.Active = true

	local tabBar = make("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 18),
		Size = UDim2.new(1, -90, 0, ROW_H - 8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { Kit.list(Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
	local close = Kit.button("✕", "dark")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 18)
	close.Size = UDim2.fromOffset(ROW_H - 8, ROW_H - 8)
	close.Parent = panel

	local content = make("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 24 + ROW_H),
		Size = UDim2.new(1, -40, 1, -(40 + ROW_H)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = if Responsive.touch then 4 else 6,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollBarImageColor3 = T.edge,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	}, { Kit.list(Enum.FillDirection.Vertical, 12), Kit.pad(2, 10, 12, 2) })

	local view: STypes.View? = nil
	local currentTab = "party"
	local opened = false
	local tabButtons: { [string]: TextButton } = {}
	local render: () -> ()

	local function act(action: string, a: any?, b: any?)
		task.spawn(function()
			local reply = deps.call(action, a, b)
			if reply.message then
				deps.toast(reply.message, if reply.ok then T.good else T.warn)
			end
		end)
	end

	-- Invites waiting for you (party invites and duel challenges).
	local function renderInvites(v: STypes.View, order: number, kind: "party" | "duel")
		local mine = {}
		for _, inv in v.invites do
			if inv.kind == kind then
				table.insert(mine, inv)
			end
		end
		if #mine == 0 then
			return
		end
		local c = card(content, order, T.lime)
		label(c, if kind == "party" then "Party invites for you" else "Duel challenges for you", 18, T.lime, F.heading, 1)
		for i, inv in mine do
			local r = personRow(c, i + 1, { userId = inv.fromId, name = inv.fromName, friend = false, busy = nil, inMyParty = false }, if kind == "party" then "Wants you in their party" else "Challenges you to a duel")
			rowButton(r, "Decline", "dark", 96, 1, function()
				act("answer", inv.fromId, { kind = kind, accept = false })
			end)
			rowButton(r, if kind == "party" then "Join" else "Accept", "primary", 96, 2, function()
				act("answer", inv.fromId, { kind = kind, accept = true })
			end)
		end
	end

	local function renderParty(v: STypes.View)
		renderInvites(v, 1, "party")
		local party = v.party
		if not party then
			local c = card(content, 2)
			label(c, "Play together", 24, T.text, F.display, 1)
			label(c, `Get up to {SocialSettings.PARTY.MAX_SIZE} friends in a party and play private rounds together. Rounds with a Roblox friend earn <font color="#40F0BE">+{math.floor(SocialSettings.PARTY.FRIEND_XP_BONUS * 100)}% XP</font>.`, 16, T.muted, nil, 2)
			local row = buttonRow(c, 3)
			pill(row, "Make a party", "primary", 180, 1, function()
				act("partyCreate")
			end)
			pill(row, "Invite friends", "dark", 170, 2, function()
				deps.inviteFriends("party")
			end)
		else
			local iLead = party.leaderId == deps.userId
			local c = card(content, 2, T.violet)
			label(c, `Your party  ·  {#party.members}/{SocialSettings.PARTY.MAX_SIZE}`, 22, T.text, F.display, 1)
			for i, m in party.members do
				local isLeader = m.userId == party.leaderId
				local isMe = m.userId == deps.userId
				local r = personRow(c, i + 1, m, if isLeader then "👑 Leader" elseif isMe then "You" else nil)
				if iLead and not isMe then
					rowButton(r, "Remove", "dark", 100, 1, function()
						act("partyKick", m.userId)
					end)
				end
			end
			local row = buttonRow(c, 100)
			if party.inGame and not party.meInGame then
				pill(row, "▶  Join party game", "primary", 210, 1, function()
					act("partyJoinGame")
				end)
			elseif iLead and not party.inGame then
				pill(row, "▶  Start party game", "primary", 210, 1, function()
					act("partyStart")
				end)
			elseif iLead and party.inGame then
				pill(row, "▶  Bring everyone in", "primary", 210, 1, function()
					act("partyStart")
				end)
			elseif not party.inGame then
				label(row, "Waiting for the leader to start…", 15, T.muted, nil, 1).Size = UDim2.new(0, 260, 0, BUTTON_H)
			end
			pill(row, "Invite friends", "dark", 160, 2, function()
				deps.inviteFriends("party")
			end)
			pill(row, "Leave party", "ghost", 140, 3, function()
				act("partyLeave")
			end)
		end

		-- people here to invite
		local others = {}
		for _, p in v.people do
			if not p.inMyParty then
				table.insert(others, p)
			end
		end
		local c = card(content, 3)
		label(c, "People in this server", 18, T.text, F.heading, 1)
		if #others == 0 then
			label(c, "Nobody else is here yet. Invite friends from Roblox and they'll join you.", 15, T.muted, nil, 2)
		end
		for i, p in others do
			local r = personRow(c, i + 1, p)
			rowButton(r, "Invite", "primary", 96, 1, function()
				act("partyInvite", p.userId)
			end)
		end
	end

	local function renderDuel(v: STypes.View)
		renderInvites(v, 1, "duel")
		local d = v.duel
		local c = card(content, 2, T.warn)
		label(c, "1v1 duel", 24, T.text, F.display, 1)
		label(c, `One round, same clues, best score wins. Played <b>{d.played}</b>  ·  Won <font color="#C8FF2E"><b>{d.wins}</b></font>`, 16, T.muted, nil, 2)
		local row = buttonRow(c, 3)
		if d.searching then
			pill(row, "Cancel search", "dark", 170, 1, function()
				act("duelCancel")
			end)
			label(row, `🔎 Looking for an opponent  ·  {d.searchers} searching. Play solo while you wait!`, 15, T.muted, nil, 2).Size = UDim2.new(0, 380, 0, 0)
		else
			pill(row, "🔎  Find an opponent", "primary", 220, 1, function()
				act("duelSearch")
			end)
			pill(row, "Invite a friend to duel", "dark", 220, 2, function()
				deps.inviteFriends("duel")
			end)
		end
		label(c, "No hints, skips or Golden Answers in duels. Leaving mid-duel hands your opponent the win.", 13, T.muted, nil, 4)

		local people = card(content, 3)
		label(people, "Challenge someone here", 18, T.text, F.heading, 1)
		if #v.people == 0 then
			label(people, "Nobody else is here yet. Find an opponent above, or invite a friend.", 15, T.muted, nil, 2)
		end
		for i, p in v.people do
			local r = personRow(people, i + 1, p)
			rowButton(r, "⚔️  Duel", "primary", 110, 1, function()
				act("duelChallenge", p.userId)
			end)
		end
	end

	local function renderInvite(v: STypes.View)
		local ref = v.referrals
		local c = card(content, 1, T.gold)
		label(c, "Invite friends, both win", 24, T.text, F.display, 1)
		label(c, `🎁 <b>Your friend</b> gets <font color="#FFCD46">{ref.welcome}</font> when they join for the first time.`, 16, T.text, nil, 2)
		label(c, `🤝 <b>You</b> get <font color="#FFCD46">{ref.perFriend}</font> once they've played their first round.`, 16, T.text, nil, 3)
		local row = buttonRow(c, 4)
		pill(row, "Invite friends", "primary", 200, 1, function()
			deps.inviteFriends("party")
		end)

		local m = card(content, 2)
		label(m, `Friends joined: <font color="#C8FF2E"><b>{ref.joined}</b></font>`, 20, T.text, F.heading, 1)
		local nextM = ref.nextMilestone
		if nextM then
			label(m, `Next: <b>{nextM.name}</b> at {nextM.friends} friend{if nextM.friends == 1 then "" else "s"}`, 15, T.muted, nil, 2)
			local track = make("Frame", { Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = T.edge, BorderSizePixel = 0, LayoutOrder = 3, Parent = m }, { Kit.corner() })
			make("Frame", { Size = UDim2.fromScale(math.clamp(ref.joined / nextM.friends, 0, 1), 1), BackgroundColor3 = T.gold, BorderSizePixel = 0, Parent = track }, { Kit.corner() })
		else
			label(m, "You've unlocked every invite reward. Legend!", 15, T.muted, nil, 2)
		end
		label(content, `Each friend counts once, up to {SocialSettings.INVITES.MAX_REWARDED} friends ({SocialSettings.INVITES.PER_DAY} a day). Rewards only count for friends who join from your invite and play a round.`, 13, T.muted, nil, 3)
	end

	render = function()
		Kit.clear(content)
		for id, b in tabButtons do
			local active = id == currentTab
			b.BackgroundColor3 = if active then T.text else T.glass
			b.TextColor3 = if active then T.ink else T.text
		end
		local v = view
		if not v then
			label(content, "Loading…", 18, T.muted)
			return
		end
		if currentTab == "party" then
			renderParty(v)
		elseif currentTab == "duel" then
			renderDuel(v)
		else
			renderInvite(v)
		end
	end

	for i, tab in TABS do
		local b = Kit.button(tab.label, "dark")
		b.AutomaticSize = Enum.AutomaticSize.X
		b.Size = UDim2.fromOffset(0, ROW_H - 8)
		b.TextSize = 15
		b.LayoutOrder = i
		Kit.pad(0, 18).Parent = b
		b.Parent = tabBar
		tabButtons[tab.id] = b
		b.Activated:Connect(function()
			currentTab = tab.id
			render()
		end)
	end

	local function closePanel()
		opened = false
		Kit.show(root, false)
	end
	close.Activated:Connect(closePanel)
	dim.Activated:Connect(closePanel)

	Responsive.watch(function()
		panel.Size = if Responsive.compact then UDim2.new(1, -12, 1, -12) else UDim2.fromScale(0.8, 0.88)
	end)

	return {
		root = root,
		open = function(tab: string?)
			currentTab = tab or currentTab
			opened = true
			Kit.show(root, true)
			render()
		end,
		close = closePanel,
		update = function(v: STypes.View)
			view = v
			if opened then
				local y = content.CanvasPosition
				render()
				task.defer(function()
					content.CanvasPosition = y
				end)
			end
		end,
		isOpen = function()
			return opened
		end,
	}
end

return Panel
