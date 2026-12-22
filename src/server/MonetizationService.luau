--!strict
-- src/server/MonetizationService.luau
-- GamePass/DevProduct F2P với chốt chặn LIVE assetId <= 0

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))

export type Hooks = {
	grantCoins: (player: Player, amount: number) -> (),
	distractCat: () -> (),
	notify: (player: Player, msg: string) -> (),
}

local MonetizationService = {}
local passCache: { [number]: { [string]: boolean } } = {}
local receipts: { [string]: boolean } = {}
local hooksRef: Hooks? = nil

function MonetizationService.init(hooks: Hooks)
	hooksRef = hooks
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(plr: Player, passId: number, purchased: boolean)
		if not purchased then
			return
		end
		local c = passCache[plr.UserId]
		if not c then
			c = {}
			passCache[plr.UserId] = c
		end
		for passKey, spec in pairs(MonetizationConfig.GAMEPASSES) do
			if spec.assetId == passId and passId > 0 then
				c[passKey] = true
				if hooksRef then
					hooksRef.notify(plr, "Unlocked " .. spec.nameEn .. "!")
				end
			end
		end
	end)
	MarketplaceService.ProcessReceipt = function(info: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
		if receipts[info.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local plr = Players:GetPlayerByUserId(info.PlayerId)
		if not plr or not hooksRef then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		for prodKey, prod in pairs(MonetizationConfig.DEV_PRODUCTS) do
			if prod.assetId == info.ProductId and prod.assetId > 0 then
				if prodKey == "distract_cat" then
					hooksRef.distractCat()
				else
					hooksRef.grantCoins(plr, prod.coins)
				end
				receipts[info.PurchaseId] = true
				hooksRef.notify(plr, "Purchased: " .. prod.nameEn)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function MonetizationService.preloadPlayerPasses(plr: Player)
	local cache: { [string]: boolean } = {}
	passCache[plr.UserId] = cache
	task.spawn(function()
		for passKey, spec in pairs(MonetizationConfig.GAMEPASSES) do
			if spec.assetId > 0 then
				local ok, owns = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(plr.UserId, spec.assetId)
				end)
				if ok and owns == true and plr.Parent ~= nil then
					cache[passKey] = true
				end
			end
		end
	end)
end

function MonetizationService.hasGamepass(plr: Player, passKey: string): boolean
	local cache = passCache[plr.UserId]
	return cache ~= nil and cache[passKey] == true
end

function MonetizationService.handleRequest(plr: Player, kind: string, key: string)
	if not hooksRef then
		return
	end
	if kind == "gamepass" then
		local spec = MonetizationConfig.GAMEPASSES[key]
		if not spec then
			return
		end
		if spec.assetId <= 0 then
			if MonetizationConfig.canUseStudioFreeTest() then
				local c = passCache[plr.UserId]
				if not c then
					c = {}
					passCache[plr.UserId] = c
				end
				c[key] = true
				hooksRef.notify(plr, "[STUDIO TEST] Unlocked " .. spec.nameEn)
			else
				hooksRef.notify(plr, "GamePass not configured (LIVE guard).")
			end
			return
		end
		MarketplaceService:PromptGamePassPurchase(plr, spec.assetId)
	elseif kind == "product" then
		local prod = MonetizationConfig.DEV_PRODUCTS[key]
		if not prod then
			return
		end
		if prod.assetId <= 0 then
			if MonetizationConfig.canUseStudioFreeTest() then
				if key == "distract_cat" then
					hooksRef.distractCat()
				else
					hooksRef.grantCoins(plr, prod.coins)
				end
				hooksRef.notify(plr, "[STUDIO TEST] Activated " .. prod.nameEn)
			else
				hooksRef.notify(plr, "DevProduct not configured (LIVE guard).")
			end
			return
		end
		MarketplaceService:PromptProductPurchase(plr, prod.assetId)
	end
end

function MonetizationService.cleanupPlayer(userId: number)
	passCache[userId] = nil
end

return MonetizationService
