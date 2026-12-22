--!strict
-- src/shared/GameConfig.luau
-- Thông số Phòng Ngủ & Nhà Bếp Khổng Lồ: 8 linh kiện Máy Phóng To, 12 móc kẹp giấy, Mèo Boss nghe tiếng ồn,
-- Máy Hút Bụi / Robot Lau Nhà, bàn phím lò xo, thước kẻ trượt ván, Nút Áo Vàng, skin & thành tựu.
-- Toạ độ khối nằm trong map (tools/map_data.py → MapLayout.luau); file này chỉ giữ luật chơi.

export type RoomId = "BEDROOM" | "KITCHEN"

export type UpgradeSpec = {
	id: string,
	nameEn: string,
	nameVi: string,
	baseCost: number,
	stepCost: number,
	maxLevel: number,
}

export type PartSpec = {
	id: string,
	nameEn: string,
	nameVi: string,
	room: RoomId,
}

export type RoomSpec = {
	id: RoomId,
	nameEn: string,
	nameVi: string,
	machine: string,
	spawnPad: string,
	catZone: string,
	cleanerModel: string,
	cleanerZone: string,
	cleanerEn: string,
	cleanerVi: string,
	goldPrefix: string,
}

export type SkinKind = "rope" | "backpack"

export type SkinSpec = {
	id: string,
	nameEn: string,
	nameVi: string,
	kind: SkinKind,
	cost: number,
	passKey: string?,
	color: { number },
}

export type AchievementSpec = {
	id: string,
	nameEn: string,
	nameVi: string,
	stat: string,
	goal: number,
	badgeId: number,
}

export type QuestSpec = {
	id: string,
	nameEn: string,
	nameVi: string,
	stat: string,
	goal: number,
	reward: number,
}

local GameConfig = {
	MAP_FOLDER_NAME = "ToyRoomMap",
	STARTING_COINS = 260,
	STARTING_HP = 100,
	CHAR_SCALE = 0.55,
	WALK_SPEED = 18,

	PART_GRAB_RANGE = 18,
	JUMP_HEIGHT = 7.5,
	MACHINE_RANGE = 18,
	PART_REWARD = 80,
	ESCAPE_REWARD = 320,
	ROOM_SWITCH_DELAY = 4.0,

	-- Móc kẹp giấy [E] + dây Beam 3D (Pha 1.1)
	GRAPPLE_BASE_RANGE = 68,
	GRAPPLE_RANGE_PER_LEVEL = 14,
	GRAPPLE_COOLDOWN = 2.0,
	GRAPPLE_MIN_COOLDOWN = 0.8,
	GRAPPLE_ROPE_SEC = 1.0,

	-- Ná dây chun [F] dụ Mèo Boss
	BAND_COOLDOWN = 3.2,
	BAND_MIN_COOLDOWN = 1.2,
	BAND_THROW_DIST = 34,
	CAT_DISTRACT_SEC = 7.0,

	-- Mèo Boss nghe tiếng ồn, rình & vồ (Pha 2.1)
	CAT_HEAR_THRESHOLD = 0.32,
	CAT_HEAR_RADIUS = 80,
	CAT_STALK_SEC = 2.4,
	CAT_STALK_SPEED = 10,
	CAT_POUNCE_RANGE = 26,
	CAT_POUNCE_TIME = 0.9, -- đủ để né khi phản xạ + độ trễ mạng ≤ 0.35s (tests/run.luau)
	CAT_POUNCE_HEIGHT = 10,
	CAT_POUNCE_RADIUS = 9.0,
	CAT_POUNCE_DAMAGE = 25,
	CAT_RECOVER_SEC = 2.2,
	CAT_PATROL_SPEED = 0.42,
	CAT_TOUCH_RADIUS = 7.5,
	CAT_TOUCH_DAMAGE = 10,
	NOISE_KEY = 0.9,
	NOISE_LANDING = 0.6,
	NOISE_GRAPPLE = 0.35,
	NOISE_COLLECT = 0.3,
	NOISE_DECAY_PER_SEC = 0.45,
	LANDING_FALL_SPEED = 70,

	-- Máy Hút Bụi / Robot Lau Nhà + lốc bụi (Pha 2.2)
	VACUUM_INTERVAL = 24,
	VACUUM_WARN_SEC = 3,
	VACUUM_DURATION_SEC = 9,
	VACUUM_PULL_RADIUS = 28,
	VACUUM_PULL_BASE = 22,
	VACUUM_PULL_PER_GRIP = 2.5,
	VACUUM_PULL_MIN = 8,
	VACUUM_SUCK_RADIUS = 4.5,
	VACUUM_SUCK_DAMAGE = 20,

	-- Bàn phím cơ lò xo (Pha 1.2)
	KEY_BOUNCE = 38,
	KEY_COOLDOWN = 0.45,
	KEY_PRESS_DEPTH = 0.9,

	-- Đệm nảy
	PILLOW_BOUNCE = 58,
	TOASTER_BOUNCE = 70,

	-- Bếp nóng theo chu kỳ (Nhà Bếp)
	STOVE_ON_SEC = 5,
	STOVE_OFF_SEC = 7,
	STOVE_DPS = 14,

	-- Nhiệm vụ phụ (Pha 3.1)
	GOLD_BUTTON_RADIUS = 4.5,
	GOLD_BUTTON_REWARD = 15,
	RULER_REWARD = 40,
	RULER_MAX_SEC = 4.0,
	RULER_BOOST = 46,

	-- Chống hack dịch chuyển (Pha 5.1)
	AC_MAX_SPEED = 42,
	AC_FALL_SPEED = 260,
	AC_TOLERANCE = 6,
	AC_IMPULSE_SPEED = 170,
	AC_IMPULSE_SEC = 1.6,
	AC_LOCK_SEC = 1.5,
	AC_SNAPBACK_DIST = 45,
	AC_SAMPLE_SEC = 0.1,

	ROOM_ORDER = { "BEDROOM", "KITCHEN" } :: { RoomId },

	ROOMS = {
		BEDROOM = {
			id = "BEDROOM",
			nameEn = "Giant Bedroom",
			nameVi = "Phòng Ngủ Khổng Lồ",
			machine = "EnlargerMachine",
			spawnPad = "SpawnPad_BEDROOM",
			catZone = "Zone_CatPatrol_BEDROOM",
			cleanerModel = "VacuumBot",
			cleanerZone = "Zone_VacuumPath_BEDROOM",
			cleanerEn = "VACUUM",
			cleanerVi = "MÁY HÚT BỤI",
			goldPrefix = "GoldButton_B",
		},
		KITCHEN = {
			id = "KITCHEN",
			nameEn = "Giant Kitchen",
			nameVi = "Nhà Bếp Khổng Lồ",
			machine = "EnlargerMachine_K",
			spawnPad = "SpawnPad_KITCHEN",
			catZone = "Zone_CatPatrol_KITCHEN",
			cleanerModel = "MopBot",
			cleanerZone = "Zone_VacuumPath_KITCHEN",
			cleanerEn = "MOP BOT",
			cleanerVi = "ROBOT LAU NHÀ",
			goldPrefix = "GoldButton_K",
		},
	} :: { [RoomId]: RoomSpec },

	PARTS = {
		{ id = "battery", nameEn = "AA Battery", nameVi = "Pin AA", room = "BEDROOM" },
		{ id = "button", nameEn = "Brass Button", nameVi = "Cúc Đồng", room = "BEDROOM" },
		{ id = "copper_coil", nameEn = "Copper Coil", nameVi = "Cuộn Dây Đồng", room = "BEDROOM" },
		{ id = "prism", nameEn = "Prism Marble", nameVi = "Bi Lăng Kính", room = "BEDROOM" },
		{ id = "gear", nameEn = "Clock Gear", nameVi = "Bánh Răng Đồng Hồ", room = "KITCHEN" },
		{ id = "magnet", nameEn = "Fridge Magnet", nameVi = "Nam Châm Tủ Lạnh", room = "KITCHEN" },
		{ id = "bulb", nameEn = "Mini Bulb", nameVi = "Bóng Đèn Mini", room = "KITCHEN" },
		{ id = "spring", nameEn = "Pen Spring", nameVi = "Lò Xo Bút Bi", room = "KITCHEN" },
	} :: { PartSpec },

	F2P_UPGRADES = {
		{ id = "long_clip", nameEn = "Long Paperclip", nameVi = "Dây Kẹp Giấy Dài", baseCost = 160, stepCost = 130, maxLevel = 5 },
		{ id = "power_band", nameEn = "Mega Rubberband", nameVi = "Ná Siêu Đàn Hồi", baseCost = 180, stepCost = 140, maxLevel = 5 },
		{ id = "cat_bell", nameEn = "Cat Toy Bell", nameVi = "Chuông Dụ Mèo", baseCost = 200, stepCost = 150, maxLevel = 5 },
		{ id = "grip_boots", nameEn = "Suction Grip Boots", nameVi = "Giày Bám Thảm", baseCost = 240, stepCost = 170, maxLevel = 5 },
		{ id = "soft_steps", nameEn = "Felt Soles", nameVi = "Đế Nỉ Êm Chân", baseCost = 220, stepCost = 160, maxLevel = 5 },
	} :: { UpgradeSpec },

	-- Skin (Pha 4.2): Balo Nút Áo & Kẹp Giấy Vàng
	SKINS = {
		{ id = "silver_clip", nameEn = "Silver Paperclip", nameVi = "Kẹp Giấy Bạc", kind = "rope", cost = 0, color = { 203, 213, 225 } },
		{ id = "golden_clip", nameEn = "Golden Paperclip", nameVi = "Kẹp Giấy Vàng", kind = "rope", cost = 1500, passKey = "golden_clip", color = { 250, 204, 21 } },
		{ id = "rainbow_clip", nameEn = "Rainbow Paperclip", nameVi = "Kẹp Giấy Cầu Vồng", kind = "rope", cost = 2400, color = { 244, 114, 182 } },
		{ id = "no_backpack", nameEn = "No Backpack", nameVi = "Không Đeo Balo", kind = "backpack", cost = 0, color = { 0, 0, 0 } },
		{ id = "button_backpack", nameEn = "Button Backpack", nameVi = "Balo Nút Áo", kind = "backpack", cost = 900, color = { 239, 68, 68 } },
		{ id = "thimble_backpack", nameEn = "Thimble Backpack", nameVi = "Balo Đê Khâu", kind = "backpack", cost = 1800, color = { 148, 163, 184 } },
	} :: { SkinSpec },

	-- Thành tựu + BadgeService (badgeId = 0: chủ game điền ID thật khi publish)
	ACHIEVEMENTS = {
		{ id = "first_escape", nameEn = "Tiny Escapee", nameVi = "Thoát Hiểm Đầu Tiên", stat = "escapes", goal = 1, badgeId = 0 },
		{ id = "escape_10", nameEn = "Room Runner", nameVi = "Chuyên Gia Thoát Phòng", stat = "escapes", goal = 10, badgeId = 0 },
		{ id = "kitchen_escape", nameEn = "Kitchen Survivor", nameVi = "Sống Sót Nhà Bếp", stat = "kitchenEscapes", goal = 1, badgeId = 0 },
		{ id = "pianist", nameEn = "Keyboard Pianist", nameVi = "Nghệ Sĩ Bàn Phím", stat = "keyPresses", goal = 60, badgeId = 0 },
		{ id = "cat_tamer", nameEn = "Cat Tamer", nameVi = "Người Thuần Mèo", stat = "distractions", goal = 25, badgeId = 0 },
		{ id = "button_hoarder", nameEn = "Button Hoarder", nameVi = "Vua Nút Áo", stat = "goldButtons", goal = 100, badgeId = 0 },
		{ id = "ruler_rider", nameEn = "Ruler Rider", nameVi = "Tay Trượt Thước Kẻ", stat = "rulerRides", goal = 20, badgeId = 0 },
	} :: { AchievementSpec },

	DAILY_QUESTS = {
		{ id = "escape", nameEn = "Escape twice", nameVi = "Thoát hiểm 2 lần", stat = "escapes", goal = 2, reward = 300 },
		{ id = "buttons", nameEn = "Collect 8 Gold Buttons", nameVi = "Gom 8 Nút Áo Vàng", stat = "goldButtons", goal = 8, reward = 250 },
		{ id = "ruler", nameEn = "Ride the ruler 3 times", nameVi = "Trượt thước kẻ 3 lần", stat = "rulerRides", goal = 3, reward = 200 },
	} :: { QuestSpec },

	GIFTCODES = {
		TINYROOM13 = 250,
		PAPERCLIP = 300,
		MEOWBOSS = 350,
	} :: { [string]: number },

	DAILY_REWARDS = { 90, 140, 210, 290, 390, 520, 780 } :: { number },
}

return GameConfig
