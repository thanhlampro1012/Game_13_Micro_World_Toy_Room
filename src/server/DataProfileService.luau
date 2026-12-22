--!strict
-- src/server/DataProfileService.luau
-- Lưu trữ DataStoreService:UpdateAsync (fallback RAM trong Studio)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

export type StoredProfile = {
	coins: number,
	escapes: number,
	streak: number,
	lastDailyDay: number,
	dailyQuestDay: number,
	dailyQuestProgress: number,
	dailyQuestClaimed: boolean,
	upgrades: { [string]: number },
	redeemedCodes: { [string]: boolean },
}

local DataProfileService = {}
local DS_NAME = "MicroWorldToyRoom_LIVE_v1"
local profiles: { [number]: StoredProfile } = {}
local dirty: { [number]: boolean } = {}
local store: DataStore? = nil

local function defaultProf(): StoredProfile
	return {
		coins = GameConfig.STARTING_COINS,
		escapes = 0,
		streak = 0,
		lastDailyDay = 0,
		dailyQuestDay = 0,
		dailyQuestProgress = 0,
		dailyQuestClaimed = false,
		upgrades = { long_clip = 0, power_band = 0, cat_bell = 0, grip_boots = 0 },
		redeemedCodes = {},
	}
end

local function utcDay(): number
	return math.floor(os.time() / 86400)
end

local function syncStats(plr: Player, p: StoredProfile)
	local ls = plr:FindFirstChild("leaderstats")
	if not ls then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = plr
		ls = f
	end
	local cObj = ls:FindFirstChild("Coins")
	if not cObj then
		local iv = Instance.new("IntValue")
		iv.Name = "Coins"
		iv.Parent = ls
		cObj = iv
	end
	local eObj = ls:FindFirstChild("Escapes")
	if not eObj then
		local iv = Instance.new("IntValue")
		iv.Name = "Escapes"
		iv.Parent = ls
		eObj = iv
	end
	local cIv = cObj :: IntValue
	cIv.Value = math.floor(p.coins)
	local eIv = eObj :: IntValue
	eIv.Value = math.floor(p.escapes)
end

function DataProfileService.init()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(DS_NAME)
	end)
	if ok then
		store = ds :: DataStore
	end
end

function DataProfileService.loadPlayer(plr: Player): StoredProfile
	local p = defaultProf()
	if store then
		local ok, raw = pcall(function()
			return (store :: DataStore):GetAsync("u_" .. tostring(plr.UserId))
		end)
		if ok and type(raw) == "table" then
			local tbl = raw :: { [string]: unknown }
			if type(tbl.coins) == "number" then
				p.coins = math.max(0, math.floor(tbl.coins :: number))
			end
			if type(tbl.escapes) == "number" then
				p.escapes = math.max(0, math.floor(tbl.escapes :: number))
			end
			if type(tbl.upgrades) == "table" then
				for uKey, uVal in pairs(tbl.upgrades :: { [string]: unknown }) do
					if type(uVal) == "number" then
						p.upgrades[uKey] = math.clamp(math.floor(uVal :: number), 0, 5)
					end
				end
			end
			if type(tbl.streak) == "number" then
				p.streak = math.max(0, math.floor(tbl.streak :: number))
			end
			if type(tbl.lastDailyDay) == "number" then
				p.lastDailyDay = math.floor(tbl.lastDailyDay :: number)
			end
			if type(tbl.dailyQuestDay) == "number" then
				p.dailyQuestDay = math.floor(tbl.dailyQuestDay :: number)
			end
			if type(tbl.dailyQuestProgress) == "number" then
				p.dailyQuestProgress = math.max(0, math.floor(tbl.dailyQuestProgress :: number))
			end
			if type(tbl.dailyQuestClaimed) == "boolean" then
				p.dailyQuestClaimed = tbl.dailyQuestClaimed :: boolean
			end
			if type(tbl.redeemedCodes) == "table" then
				for cKey, cFlag in pairs(tbl.redeemedCodes :: { [string]: unknown }) do
					if cFlag == true then
						p.redeemedCodes[cKey] = true
					end
				end
			end
		end
	end
	local today = utcDay()
	if p.dailyQuestDay ~= today then
		p.dailyQuestDay = today
		p.dailyQuestProgress = 0
		p.dailyQuestClaimed = false
	end
	profiles[plr.UserId] = p
	dirty[plr.UserId] = false
	syncStats(plr, p)
	return p
end

function DataProfileService.get(plr: Player): StoredProfile
	return profiles[plr.UserId] or DataProfileService.loadPlayer(plr)
end

function DataProfileService.addCoins(plr: Player, amount: number, doublePass: boolean)
	local p = DataProfileService.get(plr)
	local gain = math.floor(amount)
	if gain > 0 and doublePass then
		gain = math.floor(gain * 2)
	end
	p.coins = math.max(0, p.coins + gain)
	dirty[plr.UserId] = true
	syncStats(plr, p)
end

function DataProfileService.recordEscape(plr: Player)
	local p = DataProfileService.get(plr)
	p.escapes += 1
	p.dailyQuestProgress = math.min(GameConfig.DAILY_QUEST_GOAL, p.dailyQuestProgress + 1)
	dirty[plr.UserId] = true
	syncStats(plr, p)
end

function DataProfileService.buyUpgrade(plr: Player, upgId: string): (boolean, string)
	local p = DataProfileService.get(plr)
	local specFound: { id: string, baseCost: number, stepCost: number, maxLevel: number }? = nil
	for _, spec in ipairs(GameConfig.F2P_UPGRADES) do
		if spec.id == upgId then
			specFound = spec
			break
		end
	end
	if not specFound then
		return false, "Invalid upgrade"
	end
	local lvl = p.upgrades[upgId] or 0
	if lvl >= specFound.maxLevel then
		return false, "Max level"
	end
	local cost = specFound.baseCost + lvl * specFound.stepCost
	if p.coins < cost then
		return false, "Not enough Coins"
	end
	p.coins -= cost
	p.upgrades[upgId] = lvl + 1
	dirty[plr.UserId] = true
	syncStats(plr, p)
	return true, "Upgraded " .. upgId .. " Lv." .. tostring(lvl + 1)
end

function DataProfileService.claimDaily(plr: Player): (boolean, number)
	local p = DataProfileService.get(plr)
	local today = utcDay()
	if p.lastDailyDay == today then
		return false, 0
	end
	p.streak = if p.lastDailyDay == today - 1 then ((p.streak % #GameConfig.DAILY_REWARDS) + 1) else 1
	p.lastDailyDay = today
	local rew = GameConfig.DAILY_REWARDS[p.streak] or 90
	DataProfileService.addCoins(plr, rew, false)
	return true, rew
end

function DataProfileService.claimQuest(plr: Player): (boolean, number)
	local p = DataProfileService.get(plr)
	if p.dailyQuestClaimed or p.dailyQuestProgress < GameConfig.DAILY_QUEST_GOAL then
		return false, 0
	end
	p.dailyQuestClaimed = true
	DataProfileService.addCoins(plr, GameConfig.DAILY_QUEST_REWARD, false)
	return true, GameConfig.DAILY_QUEST_REWARD
end

function DataProfileService.redeemCode(plr: Player, rawCode: string): (boolean, number)
	local code = string.upper(string.gsub(rawCode, "%s+", ""))
	local rew = GameConfig.GIFTCODES[code]
	if not rew then
		return false, 0
	end
	local p = DataProfileService.get(plr)
	if p.redeemedCodes[code] then
		return false, 0
	end
	p.redeemedCodes[code] = true
	DataProfileService.addCoins(plr, rew, false)
	return true, rew
end

function DataProfileService.savePlayer(userId: number)
	if not store or not dirty[userId] then
		return
	end
	local snap = profiles[userId]
	if not snap then
		return
	end
	dirty[userId] = false
	local ok = pcall(function()
		(store :: DataStore):UpdateAsync("u_" .. tostring(userId), function(_old: unknown)
			return snap
		end)
	end)
	if not ok then
		dirty[userId] = true
	end
end

function DataProfileService.cleanupPlayer(userId: number)
	DataProfileService.savePlayer(userId)
	profiles[userId] = nil
	dirty[userId] = nil
end

function DataProfileService.saveAllActive()
	for _, plr in ipairs(Players:GetPlayers()) do
		DataProfileService.savePlayer(plr.UserId)
	end
end

return DataProfileService
