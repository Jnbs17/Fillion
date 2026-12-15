--!strict
--[[
	Standings: the leaderboard shown after every clue.

	Rows start in the places players held before the clue and slide to their
	new places, with the points they just won counting in and arrows for
	anyone who moved up or down.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Kit = require(script.Parent.Kit)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Standings = {}

local ROW_HEIGHT = 58
local ROW_GAP = 8
local MAX_ROWS = 8

export type Standings = {
	root: CanvasGroup,
	play: (rows: { Types.TableRow }, title: string, myUserId: number) -> (),
	hide: () -> (),
}

local function yFor(rank: number): UDim2
	return UDim2.fromOffset(0, (rank - 1) * (ROW_HEIGHT + ROW_GAP))
end

function Standings.build(parent: Instance): Standings
	local root = make("CanvasGroup", {
		Name = "Standings",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 124),
		Size = UDim2.new(0.92, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.glass,
		BackgroundTransparency = 0.22,
		Visible = false,
		Parent = parent,
	}, {
		Kit.corner(28),
		Kit.stroke(T.line, 1, 0.86),
		Kit.sheen(),
		make("UISizeConstraint", { MaxSize = Vector2.new(620, math.huge) }),
		Kit.pad(22, 24),
		Kit.list(Enum.FillDirection.Vertical, 14),
	})
	local chip = Kit.chip("LEADERBOARD", T.lime)
	chip.LayoutOrder = 1
	chip.Parent = root
	local title = Kit.text({ Text = "", FontFace = F.display, TextSize = 28, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2, Parent = root })
	local board = make("Frame", { Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, LayoutOrder = 3, Parent = root })

	local token = 0

	local function play(rows: { Types.TableRow }, titleText: string, me: number)
		token += 1
		local myToken = token
		title.Text = titleText
		Kit.clear(board)
		local count = math.min(#rows, MAX_ROWS)
		board.Size = UDim2.new(1, 0, 0, count * (ROW_HEIGHT + ROW_GAP) - ROW_GAP)

		for rank = 1, count do
			local row = rows[rank]
			local isMe = row.userId == me
			local from = math.clamp(row.previousRank or rank, 1, count)
			local frame = make("Frame", {
				Position = yFor(from),
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = if rank == 1 then T.lime else T.panel2,
				BackgroundTransparency = if rank == 1 then 0.88 else 0.1,
				ZIndex = if isMe then 3 else 2,
				Parent = board,
			}, {
				Kit.corner(14),
				Kit.stroke(if isMe then T.lime else T.line, if isMe then 2 else 1, if isMe then 0 else 0.9),
				Kit.pad(8, 14),
			})
			Kit.text({ Text = tostring(rank), FontFace = F.display, TextSize = 24, TextColor3 = if rank == 1 then T.lime else T.text, Size = UDim2.new(0, 28, 1, 0), Parent = frame })
			local av = Kit.avatar(row.userId, row.name, 40)
			av.Position = UDim2.fromOffset(34, 1)
			av.Parent = frame
			Kit.text({ Text = row.name, FontFace = F.bodyBold, TextSize = 18, Position = UDim2.fromOffset(84, 0), Size = UDim2.new(1, -260, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = frame })

			-- movement arrow
			local moved = from - rank
			if moved ~= 0 then
				Kit.text({
					Text = if moved > 0 then `▲{moved}` else `▼{-moved}`,
					FontFace = F.heading,
					TextSize = 13,
					TextColor3 = if moved > 0 then T.good else T.bad,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -150, 0, 0),
					Size = UDim2.new(0, 40, 1, 0),
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = frame,
				})
			end
			-- points just won
			if row.gained > 0 then
				local gainedChip = Kit.chip(`+{row.gained}`, T.lime, true)
				gainedChip.AnchorPoint = Vector2.new(1, 0.5)
				gainedChip.Position = UDim2.new(1, -78, 0.5, 0)
				gainedChip.Parent = frame
				Kit.pop(gainedChip, 0.6)
			end
			-- total so far, counting up
			local total = Kit.text({
				Text = tostring(row.score - row.gained),
				FontFace = F.display,
				TextSize = 24,
				TextColor3 = T.text,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, 70, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = frame,
			})
			task.delay(0.35, function()
				if token ~= myToken then
					return
				end
				Kit.tween(frame, 0.6, { Position = yFor(rank) }, Enum.EasingStyle.Quint)
				local start = row.score - row.gained
				for i = 1, 10 do
					if token ~= myToken then
						return
					end
					total.Text = tostring(math.floor(start + row.gained * i / 10 + 0.5))
					task.wait(0.04)
				end
			end)
		end
		Kit.show(root, true)
	end

	local function hide()
		token += 1
		Kit.show(root, false)
	end

	return { root = root, play = play, hide = hide }
end

return Standings
