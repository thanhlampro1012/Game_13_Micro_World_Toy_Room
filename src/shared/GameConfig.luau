--!strict
-- src/shared/GameConfig.luau
-- Thông số phòng ngủ khổng lồ tỷ lệ 50x, 4 linh kiện Máy Phóng To, 6 móc kẹp giấy, Mèo Boss & Máy Hút Bụi

local GameConfig = {
	MAP_FOLDER_NAME = "ToyRoomMap",
	STARTING_COINS = 260,
	STARTING_HP = 100,

	PART_GRAB_RANGE = 18,
	MACHINE_RANGE = 18,
	GRAPPLE_BASE_RANGE = 68,
	GRAPPLE_COOLDOWN = 2.0,
	BAND_COOLDOWN = 3.2,
	CAT_DISTRACT_SEC = 7.0,
	VACUUM_INTERVAL = 24,
	VACUUM_WARN_SEC = 3,
	VACUUM_DURATION_SEC = 9,
	ESCAPE_REWARD = 320,
	PART_REWARD = 80,

	ENLARGER_POS = Vector3.new(0, 43.5, -52),

	PARTS = {
		{ id = "battery", nameEn = "AA Battery", nameVi = "Pin AA", pos = Vector3.new(-32, 3.5, 22), color = { 250, 204, 21 } },
		{ id = "button", nameEn = "Brass Button", nameVi = "Cúc Đồng", pos = Vector3.new(36, 12.5, 16), color = { 249, 115, 22 } },
		{ id = "copper_coil", nameEn = "Copper Coil", nameVi = "Cuộn Dây", pos = Vector3.new(-28, 28.5, -20), color = { 56, 189, 248 } },
		{ id = "prism", nameEn = "Prism Marble", nameVi = "Bi Lăng Kính", pos = Vector3.new(26, 28.5, -22), color = { 168, 85, 247 } },
	},

	HOOK_ANCHORS = {
		Vector3.new(-22, 29, 4),
		Vector3.new(22, 29, 4),
		Vector3.new(-24, 30, -24),
		Vector3.new(24, 30, -24),
		Vector3.new(0, 38, -36),
		Vector3.new(0, 46, -50),
	},

	F2P_UPGRADES = {
		{ id = "long_clip", nameEn = "Long Paperclip", nameVi = "Dây Kẹp Giấy Dài", baseCost = 160, stepCost = 130, maxLevel = 5 },
		{ id = "power_band", nameEn = "Mega Rubberband", nameVi = "Ná Siêu Đàn Hồi", baseCost = 180, stepCost = 140, maxLevel = 5 },
		{ id = "cat_bell", nameEn = "Cat Toy Bell", nameVi = "Chuông Dụ Mèo", baseCost = 200, stepCost = 150, maxLevel = 5 },
		{ id = "grip_boots", nameEn = "Suction Grip Boots", nameVi = "Giày Bám Thảm", baseCost = 240, stepCost = 170, maxLevel = 5 },
	},

	GIFTCODES = {
		TINYROOM13 = 250,
		PAPERCLIP = 300,
		MEOWBOSS = 350,
	},

	DAILY_REWARDS = { 90, 140, 210, 290, 390, 520, 780 },
	DAILY_QUEST_GOAL = 2,
	DAILY_QUEST_REWARD = 300,
}

return GameConfig
