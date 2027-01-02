--!strict
-- src/server/DataProfileService.luau
-- Hồ sơ người chơi v2: DataStoreService:UpdateAsync, KHÔNG ghi đè khi tải thất bại (chống mất dữ liệu),
-- chỉ số trọn đời + chỉ số trong ngày (nhiệm vụ), skin, thành tựu + BadgeService, lịch sử giao dịch Robux (chống cộng đôi).

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Progression = require(Shared:WaitForChild("Progression"))
local AnalyticsManager = require(script.Parent:WaitForChild("AnalyticsManager"))

type QuestState = GameTypes.QuestState

export type SessionLock = {
	jobId: string,
	lockedAt: number,
}

export type StoredProfile = {
	v: number,
	sessionLock: SessionLock?,
	coins: number,
	streak: number,
	lastDailyDay: number,
	upgrades: { [string]: number },
	redeemedCodes: { [string]: boolean },
	stats: { [string]: number },
	day: number,
	dayStats: { [string]: number },
	questsClaimed: { [string]: boolean },
	ownedSkins: { [string]: boolean },
	equippedRope: string,
	equippedBackpack: string,
	achievements: { [string]: boolean },
	purchases: { string },
	graphicsQuality: number,
}

-- nameEn/nameVi (nếu có) được chèn làm tham số {1} theo ngôn ngữ người chơi khi hiện toast
export type ActionResult = {
	ok: boolean,
	key: string,
	args: { string | number },
	nameEn: string?,
	nameVi: string?,
}

local DataProfileService = {}
local IS_STUDIO = game:GetService("RunService"):IsStudio()
local DS_NAME = "MicroWorldToyRoom_LIVE_v1"
local EFFECTIVE_DS_NAME = if IS_STUDIO then "MicroWorldToyRoom_STUDIO_v1" else DS_NAME
local STAT_KEYS = { "escapes", "kitchenEscapes", "keyPresses", "distractions", "goldButtons", "rulerRides" }
local MAX_PURCHASE_LOG = 60
local SESSION_LOCK_TTL_SEC = 300
local CURRENT_JOB_ID = if #game.JobId > 0 then game.JobId else HttpService:GenerateGUID(false)

local profiles: { [number]: StoredProfile } = {}
local savesInFlight = 0
local dirty: { [number]: boolean } = {}
local loadOk: { [number]: boolean } = {}
local writing: { [number]: boolean } = {}
local closing: { [number]: boolean } = {}
local store: DataStore? = nil

local function utcDay(): number
	return math.floor(os.time() / 86400)
end

local function defaultProf(): StoredProfile
	local stats: { [string]: number } = {}
	for _, k in ipairs(STAT_KEYS) do
		stats[k] = 0
	end
	return {
		v = 2,
		sessionLock = nil,
		coins = GameConfig.STARTING_COINS,
		streak = 0,
		lastDailyDay = 0,
		upgrades = { long_clip = 0, power_band = 0, cat_bell = 0, grip_boots = 0, soft_steps = 0 },
		redeemedCodes = {},
		stats = stats,
		day = utcDay(),
		dayStats = {},
		questsClaimed = {},
		ownedSkins = { silver_clip = true, no_backpack = true },
		equippedRope = "silver_clip",
		equippedBackpack = "no_backpack",
		achievements = {},
		purchases = {},
		graphicsQuality = 3,
	}
end

local function num(v: unknown, lo: number, hi: number): number?
	if type(v) == "number" and v == v then
		return math.clamp(math.floor(v), lo, hi)
	end
	return nil
end

local function skinExists(id: string, kind: GameConfig.SkinKind): boolean
	for _, s in ipairs(GameConfig.SKINS) do
		if s.id == id and s.kind == kind then
			return true
		end
	end
	return false
end

-- Đọc dữ liệu thô (kể cả bản v1 cũ) thành hồ sơ v2 hợp lệ
local function decode(raw: { [string]: unknown }): StoredProfile
	local p = defaultProf()
	p.coins = num(raw.coins, 0, 1e9) or p.coins
	p.streak = num(raw.streak, 0, 7) or 0
	p.lastDailyDay = num(raw.lastDailyDay, 0, 1e7) or 0
	if type(raw.upgrades) == "table" then
		for k, val in pairs(raw.upgrades :: { [string]: unknown }) do
			local lvl = num(val, 0, 5)
			if lvl and p.upgrades[k] ~= nil then
				p.upgrades[k] = lvl
			end
		end
	end
	if type(raw.redeemedCodes) == "table" then
		for k, flag in pairs(raw.redeemedCodes :: { [string]: unknown }) do
			if flag == true then
				p.redeemedCodes[k] = true
			end
		end
	end
	if type(raw.stats) == "table" then
		local st = raw.stats :: { [string]: unknown }
		for _, k in ipairs(STAT_KEYS) do
			p.stats[k] = num(st[k], 0, 1e9) or 0
		end
	end
	-- v1: escapes ở gốc
	local legacyEsc = num(raw.escapes, 0, 1e9)
	if legacyEsc and legacyEsc > (p.stats.escapes or 0) then
		p.stats.escapes = legacyEsc
	end
	p.day = num(raw.day, 0, 1e7) or num(raw.dailyQuestDay, 0, 1e7) or utcDay()
	if type(raw.dayStats) == "table" then
		for k, val in pairs(raw.dayStats :: { [string]: unknown }) do
			local n = num(val, 0, 1e6)
			if n then
				p.dayStats[k] = n
			end
		end
	elseif num(raw.dailyQuestProgress, 0, 1e6) then
		p.dayStats.escapes = num(raw.dailyQuestProgress, 0, 1e6) or 0
	end
	if type(raw.questsClaimed) == "table" then
		for k, flag in pairs(raw.questsClaimed :: { [string]: unknown }) do
			if flag == true then
				p.questsClaimed[k] = true
			end
		end
	elseif raw.dailyQuestClaimed == true then
		p.questsClaimed.escape = true
	end
	if type(raw.ownedSkins) == "table" then
		for k, flag in pairs(raw.ownedSkins :: { [string]: unknown }) do
			if flag == true and (skinExists(k, "rope") or skinExists(k, "backpack")) then
				p.ownedSkins[k] = true
			end
		end
	end
	if type(raw.equippedRope) == "string" and p.ownedSkins[raw.equippedRope :: string] and skinExists(raw.equippedRope :: string, "rope") then
		p.equippedRope = raw.equippedRope :: string
	end
	if type(raw.equippedBackpack) == "string" and p.ownedSkins[raw.equippedBackpack :: string] and skinExists(raw.equippedBackpack :: string, "backpack") then
		p.equippedBackpack = raw.equippedBackpack :: string
	end
	if type(raw.achievements) == "table" then
		for k, flag in pairs(raw.achievements :: { [string]: unknown }) do
			if flag == true then
				p.achievements[k] = true
			end
		end
	end
	if type(raw.purchases) == "table" then
		for _, id in ipairs(raw.purchases :: { unknown }) do
			if type(id) == "string" and #p.purchases < MAX_PURCHASE_LOG then
				table.insert(p.purchases, id :: string)
			end
		end
	end
	p.graphicsQuality = num(raw.graphicsQuality, 1, 3) or 3
	return p
end

local function rollDay(p: StoredProfile)
	local today = utcDay()
	if p.day ~= today then
		p.day = today
		p.dayStats = {}
		p.questsClaimed = {}
	end
end

local function syncStats(plr: Player, p: StoredProfile)
	local ls = plr:FindFirstChild("leaderstats")
	if not ls then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = plr
		ls = f
	end
	local folder = ls :: Instance
	local function setInt(name: string, value: number)
		local obj = folder:FindFirstChild(name)
		if not obj then
			local iv = Instance.new("IntValue")
			iv.Name = name
			iv.Parent = folder
			obj = iv
		end
		if obj and obj:IsA("IntValue") then
			obj.Value = math.floor(value)
		end
	end
	setInt("Coins", p.coins)
	setInt("Escapes", p.stats.escapes or 0)
end

function DataProfileService.init()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(EFFECTIVE_DS_NAME)
	end)
	if ok then
		store = ds
	end
end

local function cloneProfile(p: StoredProfile): StoredProfile
	local copy = table.clone(p)
	copy.upgrades = table.clone(p.upgrades)
	copy.redeemedCodes = table.clone(p.redeemedCodes)
	copy.stats = table.clone(p.stats)
	copy.dayStats = table.clone(p.dayStats)
	copy.questsClaimed = table.clone(p.questsClaimed)
	copy.ownedSkins = table.clone(p.ownedSkins)
	copy.achievements = table.clone(p.achievements)
	copy.purchases = table.clone(p.purchases)
	return copy
end

local function hasForeignLock(raw: unknown, nowSec: number): boolean
	if type(raw) ~= "table" then
		return false
	end
	local lock = (raw :: { [string]: unknown }).sessionLock
	if type(lock) ~= "table" then
		return false
	end
	local lt = lock :: { [string]: unknown }
	local jobId = lt.jobId
	if type(jobId) ~= "string" or jobId == "" or jobId == CURRENT_JOB_ID then
		return false
	end
	local lockedAt = if type(lt.lockedAt) == "number" then lt.lockedAt else 0
	return (nowSec - lockedAt) < SESSION_LOCK_TTL_SEC
end

local function ownsLock(raw: unknown): boolean
	if type(raw) ~= "table" then
		return false
	end
	local lock = (raw :: { [string]: unknown }).sessionLock
	if type(lock) ~= "table" then
		return false
	end
	return (lock :: { [string]: unknown }).jobId == CURRENT_JOB_ID
end

function DataProfileService.loadPlayer(plr: Player): StoredProfile
	local p = defaultProf()
	local ok = store == nil -- không có DataStore (offline) thì coi như "tải xong" nhưng không lưu được
	if store then
		local ds = store :: DataStore
		local key = "u_" .. tostring(plr.UserId)
		for attempt = 1, 3 do
			local acquired: StoredProfile? = nil
			local success = pcall(function()
				ds:UpdateAsync(key, function(raw: unknown)
					acquired = nil
					local nowSec = os.time()
					if hasForeignLock(raw, nowSec) then
						return nil -- server khác đang giữ khoá phiên: không ghi đè
					end
					local decoded = if type(raw) == "table" then decode(raw :: { [string]: unknown }) else defaultProf()
					decoded.sessionLock = { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
					acquired = decoded
					return decoded
				end)
			end)
			if success and acquired ~= nil then
				ok = true
				p = acquired
				break
			end
			if attempt < 3 then
				task.wait(attempt)
			end
		end
	end
	if plr.Parent == nil then
		if ok and store then
			local dsRef = store :: DataStore
			local releaseKey = "u_" .. tostring(plr.UserId)
			savesInFlight += 1
			task.spawn(function()
				pcall(function()
					dsRef:UpdateAsync(releaseKey, function(raw: unknown)
						if not ownsLock(raw) then
							return nil
						end
						local nextTbl = table.clone(raw :: { [string]: unknown })
						nextTbl.sessionLock = nil
						return nextTbl
					end)
				end)
				savesInFlight = math.max(0, savesInFlight - 1)
			end)
		end
		return p
	end
	rollDay(p)
	profiles[plr.UserId] = p
	dirty[plr.UserId] = false
	loadOk[plr.UserId] = ok and store ~= nil
	syncStats(plr, p)
	return p
end

function DataProfileService.isLoaded(plr: Player): boolean
	return profiles[plr.UserId] ~= nil and not closing[plr.UserId]
end

function DataProfileService.isPersistent(plr: Player): boolean
	return loadOk[plr.UserId] == true
end

-- Không bao giờ gọi DataStore ở đây: nếu hồ sơ chưa tải xong (hoặc người chơi đã rời) thì trả hồ sơ TẠM
-- không lưu — tránh tải đôi (lần sau ghi đè lần trước) và tránh tạo lại hồ sơ cho người đã thoát.
function DataProfileService.get(plr: Player): StoredProfile
	local p = profiles[plr.UserId]
	if p then
		rollDay(p)
		return p
	end
	local tmp = defaultProf()
	rollDay(tmp)
	return tmp
end

function DataProfileService.hasStore(): boolean
	return store ~= nil
end

local function touch(plr: Player, p: StoredProfile)
	if profiles[plr.UserId] ~= p then
		return -- hồ sơ tạm: không đánh dấu lưu
	end
	dirty[plr.UserId] = true
	syncStats(plr, p)
end

-- mult: hệ số Xu (x2 pass, VIP, FriendBonus...) chỉ áp cho phần thưởng chơi game, không áp cho quà/mã/nạp
function DataProfileService.addCoins(plr: Player, amount: number, mult: number, txType: string?, itemSku: string?): number
	local p = DataProfileService.get(plr)
	local gain = math.floor(amount * (if amount > 0 then math.max(1, mult) else 1))
	p.coins = math.max(0, p.coins + gain)
	touch(plr, p)
	if gain > 0 then
		AnalyticsManager.logCoinSource(plr, gain, p.coins, txType or Enum.AnalyticsEconomyTransactionType.Gameplay.Name, itemSku)
	elseif gain < 0 then
		AnalyticsManager.logCoinSink(plr, -gain, p.coins, txType or Enum.AnalyticsEconomyTransactionType.Shop.Name, itemSku)
	end
	return gain
end

function DataProfileService.setGraphicsQuality(plr: Player, level: number): number
	local clamped = Progression.clampGraphicsQuality(level)
	local p = DataProfileService.get(plr)
	if p.graphicsQuality ~= clamped then
		p.graphicsQuality = clamped
		touch(plr, p)
	end
	return clamped
end

-- Bản sao dạng StatGoal để truyền vào Progression (bảng Luau bất biến kiểu)
local ACH_GOALS: { Progression.StatGoal } = {}
for _, a in ipairs(GameConfig.ACHIEVEMENTS) do
	table.insert(ACH_GOALS, { id = a.id, stat = a.stat, goal = a.goal })
end

local function awardBadges(plr: Player, ids: { string })
	for _, id in ipairs(ids) do
		for _, a in ipairs(GameConfig.ACHIEVEMENTS) do
			if a.id == id and a.badgeId > 0 then
				task.spawn(function()
					pcall(function()
						BadgeService:AwardBadgeAsync(plr.UserId, a.badgeId)
					end)
				end)
			end
		end
	end
end

-- Tăng chỉ số (trọn đời + hôm nay); trả về danh sách thành tựu vừa mở
function DataProfileService.bumpStat(plr: Player, stat: string, n: number): { string }
	local p = DataProfileService.get(plr)
	p.stats[stat] = (p.stats[stat] or 0) + n
	p.dayStats[stat] = (p.dayStats[stat] or 0) + n
	local fresh = Progression.newAchievements(p.stats, ACH_GOALS, p.achievements)
	for _, id in ipairs(fresh) do
		p.achievements[id] = true
	end
	touch(plr, p)
	if #fresh > 0 then
		awardBadges(plr, fresh)
	end
	return fresh
end

function DataProfileService.quests(plr: Player): { QuestState }
	local p = DataProfileService.get(plr)
	local out: { QuestState } = {}
	for _, q in ipairs(GameConfig.DAILY_QUESTS) do
		table.insert(out, {
			id = q.id,
			progress = Progression.questProgress(p.dayStats, q.stat, q.goal),
			goal = q.goal,
			reward = q.reward,
			claimed = p.questsClaimed[q.id] == true,
		})
	end
	return out
end

function DataProfileService.buyUpgrade(plr: Player, upgId: string): ActionResult
	local p = DataProfileService.get(plr)
	local spec: GameConfig.UpgradeSpec? = nil
	for _, s in ipairs(GameConfig.F2P_UPGRADES) do
		if s.id == upgId then
			spec = s
			break
		end
	end
	if spec == nil then
		return { ok = false, key = "msg_invalid", args = {} }
	end
	local lvl = p.upgrades[upgId] or 0
	local cost = Progression.upgradeCost(spec, lvl)
	if cost == nil then
		return { ok = false, key = "msg_upgrade_max", args = {} }
	end
	if p.coins < cost then
		return { ok = false, key = "msg_no_coins", args = {} }
	end
	p.coins -= cost
	p.upgrades[upgId] = lvl + 1
	touch(plr, p)
	AnalyticsManager.logCoinSink(plr, cost, p.coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, "upgrade_" .. upgId)
	return { ok = true, key = "msg_upgraded", args = { lvl + 1 }, nameEn = spec.nameEn, nameVi = spec.nameVi }
end

function DataProfileService.claimDaily(plr: Player): ActionResult
	local p = DataProfileService.get(plr)
	local today = utcDay()
	local streak, can = Progression.nextStreak(p.lastDailyDay, today, p.streak, #GameConfig.DAILY_REWARDS)
	if not can then
		return { ok = false, key = "msg_daily_done", args = {} }
	end
	p.streak = streak
	p.lastDailyDay = today
	local rew = GameConfig.DAILY_REWARDS[streak] or GameConfig.DAILY_REWARDS[1]
	DataProfileService.addCoins(plr, rew, 1, Enum.AnalyticsEconomyTransactionType.TimedReward.Name, "reward_daily_" .. tostring(streak))
	return { ok = true, key = "msg_daily", args = { rew, streak } }
end

function DataProfileService.dailyReady(plr: Player): boolean
	local p = DataProfileService.get(plr)
	return p.lastDailyDay ~= utcDay()
end

function DataProfileService.claimQuest(plr: Player, questId: string): ActionResult
	local p = DataProfileService.get(plr)
	for _, q in ipairs(GameConfig.DAILY_QUESTS) do
		if q.id == questId then
			if p.questsClaimed[q.id] or Progression.questProgress(p.dayStats, q.stat, q.goal) < q.goal then
				return { ok = false, key = "msg_quest_not", args = {} }
			end
			p.questsClaimed[q.id] = true
			DataProfileService.addCoins(plr, q.reward, 1, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "quest_" .. q.id)
			return { ok = true, key = "msg_quest", args = { q.reward } }
		end
	end
	return { ok = false, key = "msg_invalid", args = {} }
end

function DataProfileService.redeemCode(plr: Player, rawCode: string): ActionResult
	local cleaned = string.gsub(rawCode, "%s+", "")
	local code = string.upper(cleaned)
	local rew = GameConfig.GIFTCODES[code]
	if rew == nil then
		return { ok = false, key = "msg_code_bad", args = {} }
	end
	local p = DataProfileService.get(plr)
	if p.redeemedCodes[code] then
		return { ok = false, key = "msg_code_bad", args = {} }
	end
	p.redeemedCodes[code] = true
	DataProfileService.addCoins(plr, rew, 1, Enum.AnalyticsEconomyTransactionType.TimedReward.Name, "reward_code_" .. code)
	return { ok = true, key = "msg_code_ok", args = { rew } }
end

local function findSkin(id: string): GameConfig.SkinSpec?
	for _, s in ipairs(GameConfig.SKINS) do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- Mua (bằng Xu) hoặc nhận skin có sẵn qua GamePass, rồi đeo luôn
function DataProfileService.buyOrEquipSkin(plr: Player, skinId: string, hasPass: boolean): ActionResult
	local p = DataProfileService.get(plr)
	local s = findSkin(skinId)
	if s == nil then
		return { ok = false, key = "msg_invalid", args = {} }
	end
	if not p.ownedSkins[s.id] then
		local spentCoins = 0
		if s.passKey ~= nil and hasPass then
			p.ownedSkins[s.id] = true
		elseif p.coins >= s.cost then
			p.coins -= s.cost
			spentCoins = s.cost
			p.ownedSkins[s.id] = true
		else
			return { ok = false, key = "msg_no_coins", args = {} }
		end
		if s.kind == "rope" then
			p.equippedRope = s.id
		else
			p.equippedBackpack = s.id
		end
		touch(plr, p)
		if spentCoins > 0 then
			AnalyticsManager.logCoinSink(plr, spentCoins, p.coins, Enum.AnalyticsEconomyTransactionType.Shop.Name, "skin_" .. s.id)
		end
		return { ok = true, key = "msg_skin_bought", args = {}, nameEn = s.nameEn, nameVi = s.nameVi }
	end
	if s.kind == "rope" then
		p.equippedRope = s.id
	else
		p.equippedBackpack = s.id
	end
	touch(plr, p)
	return { ok = true, key = "msg_skin_equipped", args = {}, nameEn = s.nameEn, nameVi = s.nameVi }
end

function DataProfileService.grantSkin(plr: Player, skinId: string)
	local p = DataProfileService.get(plr)
	if findSkin(skinId) and not p.ownedSkins[skinId] then
		p.ownedSkins[skinId] = true
		touch(plr, p)
	end
end

function DataProfileService.skinColor(id: string): Color3
	local s = findSkin(id)
	if s then
		return Color3.fromRGB(s.color[1], s.color[2], s.color[3])
	end
	return Color3.fromRGB(203, 213, 225)
end

-- Giao dịch Robux: chống cộng đôi kể cả sau khi server khởi động lại
function DataProfileService.hasPurchase(plr: Player, purchaseId: string): boolean
	local p = DataProfileService.get(plr)
	return table.find(p.purchases, purchaseId) ~= nil
end

function DataProfileService.recordPurchase(plr: Player, purchaseId: string, coins: number, itemSku: string?): (boolean, boolean)
	local uid = plr.UserId
	local p = profiles[uid]
	if not p or writing[uid] or closing[uid] then
		return false, false -- chưa tải hồ sơ hoặc đang lưu: để Roblox gọi lại sau
	end
	if table.find(p.purchases, purchaseId) then
		return true, true
	end
	local gain = math.max(0, math.floor(coins))
	if store then
		if not loadOk[uid] then
			return false, false -- hồ sơ tạm không có lock: tuyệt đối không xác nhận Robux
		end
		local ds = store :: DataStore
		local snap = cloneProfile(p)
		snap.coins = math.max(0, snap.coins + gain)
		table.insert(snap.purchases, purchaseId)
		while #snap.purchases > MAX_PURCHASE_LOG do
			table.remove(snap.purchases, 1)
		end
		snap.sessionLock = { jobId = CURRENT_JOB_ID, lockedAt = os.time() }
		writing[uid] = true
		savesInFlight += 1
		local ok, result = pcall(function()
			return ds:UpdateAsync("u_" .. tostring(uid), function(oldRaw: unknown)
				if not ownsLock(oldRaw) then
					return nil
				end
				return snap
			end)
		end)
		savesInFlight -= 1
		writing[uid] = nil
		if not ok or result == nil then
			return false, false -- lưu lỗi: KHÔNG sửa RAM để lần retry sau không trả PurchaseGranted giả
		end
	end
	p.coins = math.max(0, p.coins + gain)
	table.insert(p.purchases, purchaseId)
	while #p.purchases > MAX_PURCHASE_LOG do
		table.remove(p.purchases, 1)
	end
	syncStats(plr, p)
	if gain > 0 then
		AnalyticsManager.logCoinSource(plr, gain, p.coins, Enum.AnalyticsEconomyTransactionType.IAP.Name, itemSku or "iap_product")
	end
	return true, false
end

function DataProfileService.savePlayer(userId: number, releaseLock: boolean?): boolean
	if not store or not loadOk[userId] then
		return not dirty[userId]
	end
	if not releaseLock and not dirty[userId] then
		return true
	end
	if releaseLock then
		closing[userId] = true
		while writing[userId] do
			task.wait(0.05)
		end
		if not loadOk[userId] or not profiles[userId] then
			return true
		end
	elseif writing[userId] or closing[userId] then
		return false
	end
	local prof = profiles[userId]
	if not prof then
		return true
	end
	local snap = cloneProfile(prof)
	snap.sessionLock = if releaseLock then nil else { jobId = CURRENT_JOB_ID, lockedAt = os.time() }
	dirty[userId] = false
	writing[userId] = true
	savesInFlight += 1
	local savedOk = false
	local lockLost = false
	for attempt = 1, 3 do
		lockLost = false
		local ok, result = pcall(function()
			return (store :: DataStore):UpdateAsync("u_" .. tostring(userId), function(oldRaw: unknown)
				if not ownsLock(oldRaw) then
					lockLost = true
					return nil
				end
				return snap
			end)
		end)
		if lockLost then
			loadOk[userId] = false
			break
		end
		if ok and result ~= nil then
			savedOk = true
			break
		end
		if attempt < 3 then
			task.wait(0.4 * attempt)
		end
	end
	savesInFlight = math.max(0, savesInFlight - 1)
	writing[userId] = nil
	if not savedOk then
		dirty[userId] = true
		return false
	end
	if releaseLock then
		loadOk[userId] = false
	end
	return true
end

function DataProfileService.cleanupPlayer(userId: number)
	DataProfileService.savePlayer(userId, true)
	closing[userId] = nil
	profiles[userId] = nil
	dirty[userId] = nil
	loadOk[userId] = nil
end

function DataProfileService.saveAllActive()
	local seen: { [number]: boolean } = {}
	local targetIds: { number } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		seen[plr.UserId] = true
		table.insert(targetIds, plr.UserId)
	end
	for uid in pairs(profiles) do
		if not seen[uid] and loadOk[uid] then
			seen[uid] = true
			table.insert(targetIds, uid)
		end
	end
	for _, uid in ipairs(targetIds) do
		savesInFlight += 1
		task.spawn(function()
			DataProfileService.savePlayer(uid, true)
			savesInFlight = math.max(0, savesInFlight - 1)
		end)
	end
end

-- BindToClose: chờ các lần lưu đang chạy (kể cả của người vừa rời) xong rồi mới cho server tắt
function DataProfileService.waitForSaves(timeoutSec: number)
	local deadline = os.clock() + timeoutSec
	while savesInFlight > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- Tự lưu định kỳ hồ sơ có thay đổi
function DataProfileService.startAutosave(intervalSec: number)
	task.spawn(function()
		while true do
			task.wait(intervalSec)
			for _, plr in ipairs(Players:GetPlayers()) do
				if dirty[plr.UserId] then
					DataProfileService.savePlayer(plr.UserId)
				end
			end
		end
	end)
end

return DataProfileService
