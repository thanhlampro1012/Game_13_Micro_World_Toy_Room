--!strict
-- src/shared/MonetizationConfig.luau
-- GamePass & DevProduct F2P cho Game 13: Micro-World: Toy Room

local RunService = game:GetService("RunService")

local MonetizationConfig = {
	DEV_FREE_TEST_IN_STUDIO = true,
	GAMEPASSES = {
		vip_explorer = { key = "vip_explorer", assetId = 0, nameEn = "VIP Tiny Explorer", priceRobux = 149 },
		double_coins = { key = "double_coins", assetId = 0, nameEn = "2x Button Coins", priceRobux = 199 },
		golden_clip = { key = "golden_clip", assetId = 0, nameEn = "Golden Paperclip Hook", priceRobux = 99 },
	},
	DEV_PRODUCTS = {
		coins_s = { key = "coins_s", assetId = 0, nameEn = "+550 Coins", coins = 550, priceRobux = 49 },
		coins_l = { key = "coins_l", assetId = 0, nameEn = "+2,200 Coins", coins = 2200, priceRobux = 149 },
		distract_cat = { key = "distract_cat", assetId = 0, nameEn = "Throw Laser Toy (Cat)", coins = 0, priceRobux = 29 },
	},
}

function MonetizationConfig.canUseStudioFreeTest(): boolean
	return MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()
end

return MonetizationConfig
