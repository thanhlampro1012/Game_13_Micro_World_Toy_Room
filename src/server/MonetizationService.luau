--!strict
-- src/server/MonetizationService.luau
-- GamePass/DevProduct F2P với chốt chặn LIVE (assetId <= 0 thì không bao giờ gọi Marketplace),
-- ghi PurchaseId vào DataStore trước khi trả PurchaseGranted (không cộng đôi sau khi server khởi động lại).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))

export type Hooks = {
	grantCoins: (player: Player, amount: number, itemSku: string?) -> (),
	saveNow: (player: Player) -> (),
	distractCat: (player: Player) -> boolean,
	canDistractCat: (player: Player) -> boolean,
	notify: (player: Player, key: string, args: { string | number }) -> (),
	hasPurchase: (player: Player, purchaseId: string) -> boolean,
	recordPurchase: (player: Player, purchaseId: string, coins: number, itemSku: string?) -> (boolean, boolean),
	isLoaded: (player: Player) -> boolean,
	canPersistPurchase: (player: Player) -> boolean,
	refresh: (player: Player) -> (),
	onPassUnlocked: (player: Player, passKey: string) -> (),
	langOf: (player: Player) -> "en" | "vi",
}

local MonetizationService = {}
local passCache: { [number]: { [string]: boolean } } = {}
local hooksRef: Hooks? = nil

local function cacheFor(userId: number): { [string]: boolean }
	local c = passCache[userId]
	if not c then
		c = {}
		passCache[userId] = c
	end
	return c
end

-- Tên vật phẩm theo ngôn ngữ người chơi (toast song ngữ)
local function label(hooks: Hooks, plr: Player, en: string, vi: string): string
	return if hooks.langOf(plr) == "vi" then vi else en
end

local function unlockPass(plr: Player, passKey: string)
	cacheFor(plr.UserId)[passKey] = true
	local hooks = hooksRef
	if hooks then
		hooks.onPassUnlocked(plr, passKey)
	end
end

function MonetizationService.init(hooks: Hooks)
	hooksRef = hooks
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(plr: Player, passId: number, purchased: boolean)
		if not purchased or passId <= 0 then
			return
		end
		for passKey, spec in pairs(MonetizationConfig.GAMEPASSES) do
			if spec.assetId == passId then
				unlockPass(plr, passKey)
				hooks.notify(plr, "msg_pass_unlocked", { label(hooks, plr, spec.nameEn, spec.nameVi) })
			end
		end
	end)
	MarketplaceService.ProcessReceipt = function(info: { PlayerId: number, ProductId: number, PurchaseId: string }): Enum.ProductPurchaseDecision
		local plr = Players:GetPlayerByUserId(info.PlayerId)
		if not plr or not hooks.isLoaded(plr) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if hooks.hasPurchase(plr, info.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		for prodKey, prod in pairs(MonetizationConfig.DEV_PRODUCTS) do
			if prod.assetId > 0 and prod.assetId == info.ProductId then
				local coinGrant = if prodKey == "distract_cat" then 0 else prod.coins
				-- Ghi biên nhận (+ Xu) bền vững vào DataStore TRƯỚC khi thực thi hiệu ứng hoặc trả PurchaseGranted
				local savedOk, already = hooks.recordPurchase(plr, info.PurchaseId, coinGrant, "iap_" .. prodKey)
				if not savedOk then
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end
				if not already then
					local refunded = false
					if prodKey == "distract_cat" then
						local execOk, triggered = pcall(hooks.distractCat, plr)
						if not execOk or not triggered then
							if not execOk then
								warn("[MonetizationService] Loi distractCat:", triggered)
							end
							-- Hoàn Xu dự phòng + lưu ngay xuống DataStore nếu đội vừa thoát phòng đúng lúc thanh toán xong
							hooks.grantCoins(plr, 120, "iap_refund_" .. prodKey)
							hooks.saveNow(plr)
							refunded = true
						end
					else
						hooks.refresh(plr)
					end
					local itemLabel = label(hooks, plr, prod.nameEn, prod.nameVi)
					if refunded then
						hooks.notify(plr, "msg_purchased", { "+120 Coins (" .. itemLabel .. ")" })
					else
						hooks.notify(plr, "msg_purchased", { itemLabel })
					end
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function MonetizationService.preloadPlayerPasses(plr: Player)
	local cache = cacheFor(plr.UserId)
	task.spawn(function()
		for passKey, spec in pairs(MonetizationConfig.GAMEPASSES) do
			if plr.Parent == nil or passCache[plr.UserId] ~= cache then
				return
			end
			if spec.assetId > 0 then
				local ok = false
				local owns = false
				for attempt = 1, 3 do
					local callOk, callRes = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(plr.UserId, spec.assetId)
					end)
					if callOk then
						ok = true
						owns = callRes == true
						break
					end
					if attempt < 3 then
						task.wait(0.5 * attempt)
					end
				end
				if ok and owns == true and plr.Parent ~= nil and passCache[plr.UserId] == cache then
					cache[passKey] = true
					unlockPass(plr, passKey)
				end
			end
		end
	end)
end

function MonetizationService.hasGamepass(plr: Player, passKey: string): boolean
	local cache = passCache[plr.UserId]
	return cache ~= nil and cache[passKey] == true
end

-- Hệ số Xu cho phần thưởng chơi game: x2 Xu Nút Áo nhân 2, VIP cộng 25%
function MonetizationService.coinMultiplier(plr: Player): number
	local m = 1
	if MonetizationService.hasGamepass(plr, "double_coins") then
		m *= 2
	end
	if MonetizationService.hasGamepass(plr, "vip_explorer") then
		m *= 1.25
	end
	return m
end

function MonetizationService.handleRequest(plr: Player, kind: string, key: string)
	local hooks = hooksRef
	if not hooks then
		return
	end
	if kind == "gamepass" then
		local spec = MonetizationConfig.GAMEPASSES[key]
		if spec == nil then
			return
		end
		if spec.assetId <= 0 then
			if MonetizationConfig.canUseStudioFreeTest() then
				unlockPass(plr, key)
				hooks.notify(plr, "msg_studio_pass", { label(hooks, plr, spec.nameEn, spec.nameVi) })
			else
				hooks.notify(plr, "msg_live_guard", {})
			end
			return
		end
		local okPrompt, promptErr = pcall(function()
			MarketplaceService:PromptGamePassPurchase(plr, spec.assetId)
		end)
		if not okPrompt then
			warn("[MonetizationService] PromptGamePassPurchase failed:", promptErr)
		end
	elseif kind == "product" then
		local prod = MonetizationConfig.DEV_PRODUCTS[key]
		if prod == nil then
			return
		end
		if key == "distract_cat" and not hooks.canDistractCat(plr) then
			return
		end
		if prod.assetId <= 0 then
			if MonetizationConfig.canUseStudioFreeTest() then
				if key == "distract_cat" then
					local execOk, triggered = pcall(hooks.distractCat, plr)
					if not execOk or not triggered then
						return
					end
				else
					hooks.grantCoins(plr, prod.coins, "studio_" .. key)
				end
				hooks.notify(plr, "msg_studio_product", { label(hooks, plr, prod.nameEn, prod.nameVi) })
			else
				hooks.notify(plr, "msg_live_guard", {})
			end
			return
		end
		if not hooks.canPersistPurchase(plr) then
			hooks.notify(plr, "msg_save_off", {})
			return
		end
		local okPrompt, promptErr = pcall(function()
			MarketplaceService:PromptProductPurchase(plr, prod.assetId)
		end)
		if not okPrompt then
			warn("[MonetizationService] PromptProductPurchase failed:", promptErr)
		end
	end
end

function MonetizationService.cleanupPlayer(userId: number)
	passCache[userId] = nil
end

return MonetizationService
