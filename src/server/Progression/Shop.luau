--!strict
--[[
	Shop: Robux purchases (developer products), handled the safe way.

	Roblox calls ProcessReceipt for every developer product bought. We:
	  1. find the player's loaded profile (not loaded yet = "try later")
	  2. skip receipts we've already granted (Roblox can send one twice)
	  3. grant the item, note the receipt, and save straight away
	  4. only answer "PurchaseGranted" once that save worked. If it didn't,
	     Roblox asks again later and step 2 stops a double grant.

	Game passes are in Passes.luau. Coin purchases are in Service.luau.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Profiles = require(script.Parent.Profiles)

local Shop = {}

-- grant(player, productId) -> true if the product is one we sell and was granted
export type Grant = (Player, number) -> boolean

function Shop.start(grant: Grant, afterGrant: (Player) -> ())
	MarketplaceService.ProcessReceipt = function(info: { [string]: any }): Enum.ProductPurchaseDecision
		local player = Players:GetPlayerByUserId(info.PlayerId)
		local profile = player and Profiles.get(player)
		if not player or not profile then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local purchaseId = tostring(info.PurchaseId)
		local receipts = profile.data.receipts
		local alreadyGranted = false
		for _, r in receipts do
			if r.id == purchaseId then
				alreadyGranted = true
				break
			end
		end
		if not alreadyGranted then
			local ok, granted = pcall(grant, player, info.ProductId)
			if not ok or not granted then
				warn(`[Fillion] unknown or failed product {info.ProductId}: {granted}`)
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			table.insert(receipts, { id = purchaseId, at = os.time() })
			Profiles.touch(player)
		end
		if not Profiles.saveNow(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if not alreadyGranted then
			task.spawn(afterGrant, player)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return Shop
