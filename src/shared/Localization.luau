--!strict
-- src/shared/Localization.luau
-- Song ngữ tự động EN/VI cho Game 13: Micro-World: Toy Room (HUD + thông báo server)

local Localization = {}
export type Lang = "en" | "vi"

local STRINGS: { [string]: { en: string, vi: string } } = {
	-- Nút HUD
	btn_grapple = { en = "HOOK [E]", vi = "MÓC [E]" },
	btn_band = { en = "SLING [F]", vi = "NÁ [F]" },
	btn_grab = { en = "GRAB [R]", vi = "NHẶT [R]" },
	btn_shop = { en = "SHOP", vi = "CỬA HÀNG" },
	btn_close = { en = "CLOSE", vi = "ĐÓNG" },
	btn_redeem = { en = "REDEEM", vi = "NHẬP MÃ" },
	btn_sfx_on = { en = "SFX", vi = "ÂM" },
	btn_sfx_off = { en = "MUTE", vi = "TẮT" },
	btn_settings = { en = "⚙", vi = "⚙" },
	btn_tab_gifts = { en = "🎁 GIFTS", vi = "🎁 QUÀ" },
	btn_tab_upgrades = { en = "⬆ UPG", vi = "⬆ NÂNG" },
	btn_tab_skins = { en = "🎨 SKINS", vi = "🎨 SKIN" },
	btn_tab_store = { en = "★ VIP", vi = "★ VIP" },
	sec_settings = { en = "SETTINGS", vi = "CÀI ĐẶT" },
	hud_set_lang = { en = "Language", vi = "Ngôn ngữ" },
	hud_set_bgm = { en = "BGM Volume", vi = "Âm lượng Nhạc" },
	hud_set_sfx = { en = "SFX Volume", vi = "Âm lượng SFX" },
	hud_set_motion = { en = "Reduce Motion", vi = "Giảm chuyển động" },
	hud_set_graphics = { en = "Graphics Quality", vi = "Mức Đồ Họa" },
	tag_gfx_low = { en = "LOW", vi = "THẤP" },
	tag_gfx_med = { en = "MEDIUM", vi = "TRUNG BÌNH" },
	tag_gfx_high = { en = "HIGH", vi = "CAO" },
	hud_friend_bonus = { en = "+{1}% Friends", vi = "+{1}% Bạn bè" },
	hud_ftue_hook = { en = "Tip: Press [E] HOOK to swing to the highlighted paperclip!", vi = "Mẹo: Nhấn [E] MÓC để đu tới kẹp giấy đang sáng!" },
	hud_ftue_part = { en = "Tip: Go to the highlighted part & press [R] GRAB!", vi = "Mẹo: Lại gần linh kiện đang sáng & nhấn [R] NHẶT!" },
	tag_on = { en = "ON", vi = "BẬT" },
	tag_off = { en = "OFF", vi = "TẮT" },
	btn_daily = { en = "DAILY GIFT", vi = "QUÀ HẰNG NGÀY" },
	btn_daily_done = { en = "GIFT CLAIMED", vi = "ĐÃ NHẬN QUÀ" },
	btn_claim = { en = "CLAIM", vi = "NHẬN" },
	btn_equip = { en = "EQUIP", vi = "ĐEO" },
	btn_equipped = { en = "EQUIPPED", vi = "ĐANG ĐEO" },
	btn_play = { en = "PLAY", vi = "VÀO PHÒNG" },
	hud_title_name = { en = "MICRO-WORLD: TOY ROOM", vi = "THẾ GIỚI TÍ HON: PHÒNG ĐỒ CHƠI" },
	hud_title_sub = { en = "2cm tall in a giant house. Grab 4 parts & escape the Cat!", vi = "Cao 2cm trong nhà khổng lồ. Gom 4 linh kiện & né Mèo Boss!" },
	hud_loading = { en = "Loading profile...", vi = "Đang tải hồ sơ..." },
	hud_ready = { en = "Safe Toy-Box Lobby · Ready!", vi = "Sảnh Hộp Đồ Chơi An Toàn · Sẵn sàng!" },
	hud_wp_enlarger = { en = "ENLARGER ({1}/{2})", vi = "MÁY PHÓNG TO ({1}/{2})" },
	hud_wp_enlarger_ready = { en = "★ BUILD NOW!", vi = "★ LẮP NGAY!" },
	hud_wp_pounce = { en = "! CAT POUNCE !", vi = "! MÈO VỒ !" },
	code_placeholder = { en = "Enter code", vi = "Nhập mã quà" },
	daily_streak = { en = "Login streak: {1} day(s)", vi = "Chuỗi đăng nhập: {1} ngày" },

	-- Mục cửa hàng
	sec_upgrades = { en = "UPGRADES", vi = "NÂNG CẤP" },
	sec_skins = { en = "SKINS", vi = "TRANG PHỤC" },
	sec_quests = { en = "DAILY QUESTS", vi = "NHIỆM VỤ HẰNG NGÀY" },
	sec_store = { en = "ROBUX STORE", vi = "CỬA HÀNG ROBUX" },
	sec_badges = { en = "ACHIEVEMENTS", vi = "THÀNH TỰU" },
	tag_max = { en = "MAX", vi = "TỐI ĐA" },
	tag_coins = { en = "Coins", vi = "Xu" },
	tag_owned = { en = "OWNED", vi = "ĐÃ CÓ" },
	tag_pass = { en = "PASS", vi = "GÓI" },
	tag_done = { en = "DONE", vi = "XONG" },
	tag_locked = { en = "LOCKED", vi = "CHƯA MỞ" },

	-- Trạng thái
	hud_parts = { en = "PARTS {1}/{2}", vi = "LINH KIỆN {1}/{2}" },
	hud_room_BEDROOM = { en = "Bedroom", vi = "Phòng Ngủ" },
	hud_room_KITCHEN = { en = "Kitchen", vi = "Nhà Bếp" },
	hud_cleaner_in = { en = "{1} in {2}s", vi = "{1} sau {2}s" },
	hud_cleaner_on = { en = "{1} ON {2}s!", vi = "{1} BẬT {2}s!" },
	hud_coins_hp = { en = "{1} Coins · {2} HP", vi = "{1} Xu · {2} HP" },
	hud_noise = { en = "NOISE", vi = "TIẾNG ỒN" },
	cat_PATROL = { en = "Cat: patrolling", vi = "Mèo: đang tuần tra" },
	cat_STALK = { en = "Cat: STALKING!", vi = "Mèo: ĐANG RÌNH!" },
	cat_STALK_you = { en = "The Cat is stalking YOU!", vi = "Mèo đang rình BẠN!" },
	cat_POUNCE = { en = "Cat: POUNCE!", vi = "Mèo: VỒ!" },
	cat_RECOVER = { en = "Cat: grooming", vi = "Mèo: đang liếm lông" },
	cat_DISTRACTED = { en = "Cat: distracted {1}s", vi = "Mèo: mải chơi {1}s" },
	stove_hot = { en = "STOVE HOT!", vi = "BẾP ĐANG NÓNG!" },

	help_title = { en = "HOW TO PLAY", vi = "CÁCH CHƠI" },
	help_body = {
		en = "You are 2cm tall in a giant house!\n• HOOK [E]: swing to the nearest golden paperclip and climb desk, bed and window.\n• SLING [F]: throw a rubberband — the Cat Boss chases it for 7s.\n• GRAB [R]: pick up glowing parts, then build the Enlarger on the windowsill.\n• Stay quiet! Keyboard keys and hard landings make NOISE — the Cat stalks and pounces on noise.\n• Avoid the Vacuum / Mop Bot vortex, ride the ruler, collect Gold Buttons for daily quests.\n• Escape the Bedroom to unlock the Giant Kitchen (hot stove!).",
		vi = "Bạn chỉ cao 2cm trong ngôi nhà khổng lồ!\n• MÓC [E]: đu tới kẹp giấy vàng gần nhất để leo bàn, giường, cửa sổ.\n• NÁ [F]: bắn dây chun — Mèo Boss đuổi theo 7 giây.\n• NHẶT [R]: nhặt linh kiện phát sáng rồi lắp Máy Phóng To trên bậu cửa sổ.\n• Giữ im lặng! Giẫm phím đàn và tiếp đất mạnh gây TIẾNG ỒN — Mèo sẽ rình và vồ.\n• Né lốc Máy Hút Bụi / Robot Lau Nhà, trượt thước kẻ, gom Nút Áo Vàng làm nhiệm vụ.\n• Thoát Phòng Ngủ để mở Nhà Bếp Khổng Lồ (coi chừng bếp nóng!).",
	},

	-- Thông báo server
	msg_banner_start = { en = "Collect 4 glowing parts & build the Enlarger on the windowsill!", vi = "Thu thập 4 linh kiện phát sáng & lắp Máy Phóng To trên bậu cửa sổ!" },
	msg_room_enter = { en = "Welcome to the {1}! Find 4 parts.", vi = "Chào mừng tới {1}! Tìm 4 linh kiện." },
	msg_part_found = { en = "{1} found {2}! ({3}/{4})", vi = "{1} đã nhặt {2}! ({3}/{4})" },
	msg_need_parts = { en = "Need all parts first ({1}/{2}).", vi = "Cần đủ linh kiện trước ({1}/{2})." },
	msg_escaped = { en = "ENLARGER ACTIVATED! Team escaped (+{1} Coins)!", vi = "MÁY PHÓNG TO ĐÃ KÍCH HOẠT! Thoát hiểm thành công (+{1} Xu)!" },
	msg_next_room = { en = "Next room: {1}", vi = "Phòng tiếp theo: {1}" },
	msg_cleaner_on = { en = "{1} TORNADO! Climb up high!", vi = "LỐC {1}! Leo lên chỗ cao ngay!" },
	msg_cat_distracted = { en = "Cat Boss chases the rubberband! ({1}s)", vi = "Mèo Boss đuổi theo dây chun! ({1}s)" },
	msg_pounce_warn = { en = "The Cat is POUNCING at you — jump aside!", vi = "Mèo sắp VỒ bạn — nhảy né ngay!" },
	msg_cat_heard = { en = "The Cat heard a noise...", vi = "Mèo nghe thấy tiếng động..." },
	msg_cat_hit = { en = "{1} was pounced by the Cat (-{2} HP)!", vi = "{1} bị Mèo vồ trúng (-{2} HP)!" },
	msg_respawn = { en = "{1} got caught and respawned.", vi = "{1} bị bắt và đã hồi sinh." },
	msg_sucked = { en = "{1} got sucked up (-{2} HP)!", vi = "{1} bị hút vào máy (-{2} HP)!" },
	msg_burned = { en = "Ouch! Hot stove!", vi = "Ui! Bếp nóng!" },
	msg_gold_button = { en = "Gold Button +{1} ({2} left)", vi = "Nút Áo Vàng +{1} (còn {2})" },
	msg_ruler_ride = { en = "Ruler ride! +{1} Coins", vi = "Trượt thước kẻ! +{1} Xu" },
	msg_upgraded = { en = "Upgraded {1} to Lv.{2}", vi = "Đã nâng {1} lên Lv.{2}" },
	msg_upgrade_max = { en = "Already max level", vi = "Đã đạt cấp tối đa" },
	msg_no_coins = { en = "Not enough Coins", vi = "Không đủ Xu" },
	msg_invalid = { en = "Invalid request", vi = "Yêu cầu không hợp lệ" },
	msg_daily = { en = "Daily gift: +{1} Coins (day {2})", vi = "Quà hằng ngày: +{1} Xu (ngày {2})" },
	msg_daily_done = { en = "Already claimed today", vi = "Hôm nay đã nhận rồi" },
	msg_quest = { en = "Quest complete: +{1} Coins", vi = "Hoàn thành nhiệm vụ: +{1} Xu" },
	msg_quest_not = { en = "Quest not finished yet", vi = "Nhiệm vụ chưa xong" },
	msg_code_ok = { en = "Code redeemed: +{1} Coins", vi = "Nhập mã thành công: +{1} Xu" },
	msg_code_bad = { en = "Invalid or used code", vi = "Mã sai hoặc đã dùng" },
	msg_skin_bought = { en = "Unlocked {1}!", vi = "Đã mở khoá {1}!" },
	msg_skin_equipped = { en = "Equipped {1}", vi = "Đang dùng {1}" },
	msg_skin_pass = { en = "{1} needs the GamePass or {2} Coins", vi = "{1} cần Gói GamePass hoặc {2} Xu" },
	msg_achievement = { en = "Achievement: {1}!", vi = "Thành tựu: {1}!" },
	msg_studio_pass = { en = "[STUDIO TEST] Unlocked {1}", vi = "[THỬ STUDIO] Đã mở {1}" },
	msg_studio_product = { en = "[STUDIO TEST] Activated {1}", vi = "[THỬ STUDIO] Đã kích hoạt {1}" },
	msg_live_guard = { en = "Store item not configured yet", vi = "Vật phẩm chưa được cấu hình" },
	msg_purchased = { en = "Purchased: {1}", vi = "Đã mua: {1}" },
	msg_pass_unlocked = { en = "Unlocked {1}!", vi = "Đã mở {1}!" },
	msg_save_off = { en = "Saving is unavailable right now — progress this session may not be kept.", vi = "Tạm thời không lưu được — tiến trình phiên này có thể không được giữ." },
	msg_cheat = { en = "Movement check: please slow down", vi = "Kiểm tra di chuyển: vui lòng chậm lại" },
	msg_friend_bonus = { en = "Friend Bonus active: +{1}% Button Coins!", vi = "Thưởng Bạn Bè đang bật: +{1}% Xu Nút Áo!" },
}

function Localization.detectLang(localeId: string?): Lang
	if type(localeId) == "string" and string.sub(string.lower(localeId), 1, 2) == "vi" then
		return "vi"
	end
	return "en"
end

function Localization.has(key: string): boolean
	return STRINGS[key] ~= nil
end

function Localization.t(lang: Lang, key: string): string
	local entry = STRINGS[key]
	if not entry then
		return key
	end
	return if lang == "vi" then entry.vi else entry.en
end

-- Thay {1}, {2}... bằng tham số (tostring)
function Localization.fmt(lang: Lang, key: string, args: { string | number }): string
	local s = Localization.t(lang, key)
	for i, v in ipairs(args) do
		local safe = string.gsub(tostring(v), "%%", "%%%%")
		s = (string.gsub(s, "{" .. tostring(i) .. "}", safe))
	end
	return s
end

return Localization
