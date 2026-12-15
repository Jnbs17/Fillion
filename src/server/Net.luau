--!strict
--[[
	Net: makes the RemoteEvents players' screens use to talk to the server,
	plus a small rate limiter so nobody can spam answers.

	Server -> player:  State, AnswerResult
	Player -> server:  Submit (an answer), Confirm (pick an autocorrect suggestion),
	                   Request ("solo" / "online" / "leave"), SetMusic (on/off)
	Stadium:           StadiumView, StadiumNotice (server -> player),
	                   StadiumRequest (player -> server)

	The server never trusts what arrives: every message is type-checked and
	rate-limited before anything else looks at it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)

local Net = {}

local folder = Instance.new("Folder")
folder.Name = Config.REMOTES_FOLDER

local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end

Net.State = remote("State")
Net.AnswerResult = remote("AnswerResult")
Net.Submit = remote("Submit")
Net.Request = remote("Request")
Net.Confirm = remote("Confirm")
Net.SetMusic = remote("SetMusic")
-- Your own stadium (see StadiumService)
Net.StadiumView = remote("StadiumView")
Net.StadiumNotice = remote("StadiumNotice")
Net.StadiumRequest = remote("StadiumRequest")

folder.Parent = ReplicatedStorage

--[[
	Token bucket per player and per kind of message: `burst` messages at once,
	refilling at `perSecond`.
]]
type Bucket = { tokens: number, last: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

function Net.allow(player: Player, kind: string, burst: number, perSecond: number): boolean
	local now = os.clock()
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local b = mine[kind]
	if not b then
		b = { tokens = burst, last = now }
		mine[kind] = b
	end
	b.tokens = math.min(burst, b.tokens + (now - b.last) * perSecond)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

return Net
