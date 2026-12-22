--!strict
-- src/shared/MonetizationConfig.luau
-- GamePass & DevProduct F2P cho Game 13: Micro-World: Toy Room
-- Pha 5.2 (chủ game làm): điền 6 assetId thật, đặt DEV_FREE_TEST_IN_STUDIO = false rồi publish.

local RunService = game:GetService("RunService")

export type PassSpec = {
	key: string,
	assetId: number,
	nameEn: string,
	nameVi: string,
	priceRobux: number,
}

export type ProductSpec = {
	key: string,
	assetId: number,
	nameEn: string,
	nameVi: string,
	coins: number,
	priceRobux: number,
}

local MonetizationConfig = {
	DEV_FREE_TEST_IN_STUDIO = true,
	GAMEPASSES = {
		vip_explorer = { key = "vip_explorer", assetId = 0, nameEn = "VIP Tiny Explorer", nameVi = "VIP Nhà Thám Hiểm Tí Hon", priceRobux = 149 },
		double_coins = { key = "double_coins", assetId = 0, nameEn = "2x Button Coins", nameVi = "x2 Xu Nút Áo", priceRobux = 199 },
		golden_clip = { key = "golden_clip", assetId = 0, nameEn = "Golden Paperclip Hook", nameVi = "Móc Kẹp Giấy Vàng", priceRobux = 99 },
	} :: { [string]: PassSpec },
	DEV_PRODUCTS = {
		coins_s = { key = "coins_s", assetId = 0, nameEn = "+550 Coins", nameVi = "+550 Xu", coins = 550, priceRobux = 49 },
		coins_l = { key = "coins_l", assetId = 0, nameEn = "+2,200 Coins", nameVi = "+2.200 Xu", coins = 2200, priceRobux = 149 },
		distract_cat = { key = "distract_cat", assetId = 0, nameEn = "Throw Laser Toy (Cat)", nameVi = "Ném Đèn Laser Dụ Mèo", coins = 0, priceRobux = 29 },
	} :: { [string]: ProductSpec },
	PASS_ORDER = { "vip_explorer", "double_coins", "golden_clip" } :: { string },
	PRODUCT_ORDER = { "coins_s", "coins_l", "distract_cat" } :: { string },
}

function MonetizationConfig.canUseStudioFreeTest(): boolean
	return MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()
end

-- Danh sách khoá còn assetId = 0 (dùng cho kiểm tra trước khi publish LIVE)
function MonetizationConfig.missingLiveIds(): { string }
	local out: { string } = {}
	for _, key in ipairs(MonetizationConfig.PASS_ORDER) do
		local spec = MonetizationConfig.GAMEPASSES[key]
		if spec == nil or spec.assetId <= 0 then
			table.insert(out, "gamepass:" .. key)
		end
	end
	for _, key in ipairs(MonetizationConfig.PRODUCT_ORDER) do
		local spec = MonetizationConfig.DEV_PRODUCTS[key]
		if spec == nil or spec.assetId <= 0 then
			table.insert(out, "product:" .. key)
		end
	end
	return out
end

return MonetizationConfig
