--!strict
--[[
	Suggest: the autocorrect card under the answer box.

	When the server can't be sure what you meant ("aubamayang", "viegil van
	dilk", or just "Silva") it sends back the closest names. They show here as
	buttons; pressing one sends Confirm with its number and locks it in.
	Typing again hides the card.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)
local T, F, make = Kit.Theme, Kit.Fonts, Kit.make

local Suggest = {}

export type Suggest = {
	frame: Frame,
	show: (text: string, options: { string }) -> (),
	hide: () -> (),
}

function Suggest.build(parent: Instance, input: TextBox, layoutOrder: number?): Suggest
	local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
	local ConfirmEvent = remotes:WaitForChild("Confirm") :: RemoteEvent

	local frame = make("Frame", {
		Name = "Suggest",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = T.panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder or 3,
		Visible = false,
		Parent = parent,
	}, {
		Kit.corner(18),
		Kit.stroke(T.lime, 1, 0.5),
		Kit.pad(12, 14),
		Kit.list(Enum.FillDirection.Vertical, 8),
	})
	local label = Kit.text({ Text = "", FontFace = F.heading, TextSize = 15, TextColor3 = T.muted, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, Parent = frame })
	local buttons = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = frame }, {
		Kit.list(Enum.FillDirection.Horizontal, 8, { Wraps = true }),
	})

	local shownFor = "" -- the text the card is for; typing something else hides it
	local busy = false

	local function hide()
		frame.Visible = false
		busy = false
	end

	local function show(text: string, options: { string })
		Kit.clear(buttons)
		busy = false
		label.Text = text
		for i, name in options do
			local b = Kit.button(if i == 1 then `✓  {name}` else name, if i == 1 then "primary" else "dark")
			b.AutomaticSize = Enum.AutomaticSize.X
			b.Size = UDim2.fromOffset(0, 46)
			b.TextSize = 17
			b.LayoutOrder = i
			Kit.pad(0, 20).Parent = b
			b.Activated:Connect(function()
				if busy then
					return
				end
				busy = true
				ConfirmEvent:FireServer(i)
			end)
			b.Parent = buttons
		end
		shownFor = input.Text
		frame.Visible = true
		Kit.pop(frame, 0.95)
		Kit.sound("tick")
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		if frame.Visible and input.Text ~= shownFor then
			hide()
		end
	end)

	return { frame = frame, show = show, hide = hide }
end

return Suggest
