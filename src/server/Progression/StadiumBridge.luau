--!strict
--[[
	StadiumBridge: where the personal-stadiums feature plugs into
	progression, without either side editing the other's files.

	The stadium feature calls, once at start-up (Main.server.luau):

	  StadiumBridge.register({
	      visit = StadiumService.visit,            -- (visitor, ownerUserId, openScreen) -> (ok, message?)
	      hasStadium = StadiumService.hasStadium,  -- (userId) -> boolean
	      applyDecoration = nil,                   -- (player, itemId) -> ()   (when decorations exist)
	  })

	Until then, Visit buttons say stadiums are coming soon.

	Progression gives the stadium feature:
	  StadiumBridge.extraSpace(player)        -> number  (1 with the Extra Stadium Space pass)
	  StadiumBridge.ownedDecorations(player)  -> { itemId }
	  StadiumBridge.equippedDecoration(player) -> itemId?
]]

local Catalog = require(game:GetService("ReplicatedStorage").Shared.Progression.Catalog)
local Profiles = require(script.Parent.Profiles)
local Passes = require(script.Parent.Passes)

export type Provider = {
	visit: (visitor: Player, ownerUserId: number, openScreen: boolean?) -> (boolean, string?),
	hasStadium: ((userId: number) -> boolean)?,
	applyDecoration: ((player: Player, itemId: string) -> ())?,
}

local StadiumBridge = {}

local provider: Provider? = nil

function StadiumBridge.register(p: Provider)
	provider = p
end

function StadiumBridge.ready(): boolean
	return provider ~= nil
end

function StadiumBridge.visit(visitor: Player, ownerUserId: number): (boolean, string?)
	local p = provider
	if not p then
		return false, "Personal stadiums are coming soon!"
	end
	local ok, success, message = pcall(p.visit, visitor, ownerUserId, true)
	if not ok then
		warn("[Fillion] stadium visit failed:", success)
		return false, "Couldn't open that stadium right now"
	end
	return success, message
end

function StadiumBridge.hasStadium(userId: number): boolean
	local p = provider
	if not p or not p.hasStadium then
		return false
	end
	local ok, result = pcall(p.hasStadium, userId)
	return ok and result == true
end

function StadiumBridge.canDecorate(): boolean
	local p = provider
	return p ~= nil and p.applyDecoration ~= nil
end

function StadiumBridge.applyDecoration(player: Player, itemId: string)
	local p = provider
	if p and p.applyDecoration then
		local ok, err = pcall(p.applyDecoration, player, itemId)
		if not ok then
			warn("[Fillion] applyDecoration failed:", err)
		end
	end
end

function StadiumBridge.extraSpace(player: Player): number
	return if Passes.has(player, "extraStadiumSpace") then 1 else 0
end

function StadiumBridge.ownedDecorations(player: Player): { string }
	local out = {}
	local profile = Profiles.get(player)
	if profile then
		for id in profile.data.inventory do
			local item = Catalog.get(id)
			if item and item.kind == "stadium" then
				table.insert(out, id)
			end
		end
	end
	return out
end

function StadiumBridge.equippedDecoration(player: Player): string?
	local profile = Profiles.get(player)
	return profile and profile.data.equipped.stadium
end

return StadiumBridge
