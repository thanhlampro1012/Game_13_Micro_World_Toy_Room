--!strict
-- src/shared/Localization.luau
-- Song ngữ tự động EN/VI cho Game 13: Micro-World: Toy Room

local Localization = {}
export type Lang = "en" | "vi"

local STRINGS: { [string]: { en: string, vi: string } } = {
	btn_grapple = { en = "PAPERCLIP [E]", vi = "MÓC KẸP [E]" },
	btn_band = { en = "SLINGSHOT [F]", vi = "NÁ CHUN [F]" },
	btn_grab = { en = "GRAB / BUILD", vi = "NHẶT / LẮP" },
	btn_shop = { en = "SHOP", vi = "CỬA HÀNG" },
	btn_close = { en = "CLOSE", vi = "ĐÓNG" },
	btn_redeem = { en = "REDEEM", vi = "NHẬP MÃ" },
	btn_sfx_on = { en = "SFX", vi = "ÂM" },
	btn_sfx_off = { en = "MUTE", vi = "TẮT" },
	help_body = {
		en = "1. You are shrunk to 2cm inside a giant bedroom! Use PAPERCLIP [E] to grapple golden anchors up to the desk & window.\n2. Use SLINGSHOT [F] to distract the giant Cat Boss for 7s, and avoid the Vacuum tornado on the rug.\n3. Collect all 4 glowing parts [R] and bring them to the Window Enlarger Machine to escape!",
		vi = "1. Bạn bị thu nhỏ còn 2cm trong phòng ngủ khổng lồ! Bấm MÓC KẸP [E] đu lên các móc vàng để leo lên bàn & bậu cửa sổ.\n2. Bấm NÁ CHUN [F] dụ Mèo Boss phân tâm 7s, và tránh lốc Máy Hút Bụi dưới thảm.\n3. Nhặt đủ 4 linh kiện phát sáng [R] mang lên Máy Phóng To trên cửa sổ để thoát hiểm!",
	},
}

function Localization.detectLang(localeId: string?): Lang
	if type(localeId) == "string" and string.sub(string.lower(localeId), 1, 2) == "vi" then
		return "vi"
	end
	return "en"
end

function Localization.t(lang: Lang, key: string): string
	local entry = STRINGS[key]
	if not entry then
		return key
	end
	return if lang == "vi" then entry.vi else entry.en
end

return Localization
