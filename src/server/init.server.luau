--!strict
-- src/server/init.server.luau
-- Khởi chạy Server cho Game 13: Micro-World: Toy Room

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemoteNames = require(Shared:WaitForChild("RemoteNames"))

local AnalyticsManager = require(script:WaitForChild("AnalyticsManager"))
local DataProfileService = require(script:WaitForChild("DataProfileService"))
local LeaderboardService = require(script:WaitForChild("LeaderboardService"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local MonetizationService = require(script:WaitForChild("MonetizationService"))
local SecurityGuard = require(script:WaitForChild("SecurityGuard"))
local ToyRoomSurvivalService = require(script:WaitForChild("ToyRoomSurvivalService"))

local oldFolder = ReplicatedStorage:FindFirstChild(RemoteNames.FOLDER_NAME)
if oldFolder then
	oldFolder:Destroy()
end
local rf = Instance.new("Folder")
rf.Name = RemoteNames.FOLDER_NAME
rf.Parent = ReplicatedStorage

local function mkR(name: string): RemoteEvent
	local e = Instance.new("RemoteEvent")
	e.Name = name
	e.Parent = rf
	return e
end

local grappleR = mkR(RemoteNames.GRAPPLE_HOOK)
local bandR = mkR(RemoteNames.FIRE_RUBBERBAND)
local collectR = mkR(RemoteNames.COLLECT_PART)
local enterGameR = mkR(RemoteNames.ENTER_GAME)
local shopR = mkR(RemoteNames.SHOP_ACTION)
local monR = mkR(RemoteNames.MONETIZE_REQUEST)
local langR = mkR(RemoteNames.SET_LANGUAGE)
local gfxR = mkR(RemoteNames.SET_GRAPHICS)
local syncR = mkR(RemoteNames.STATE_SYNC)
local toastR = mkR(RemoteNames.TOAST_NOTIFY)
local fxR = mkR(RemoteNames.FX_CUE)

local mapFolder = MapBuilder.ensureMapBuilt()
LeaderboardService.init(mapFolder)
DataProfileService.init()
DataProfileService.startAutosave(60)

local notify = ToyRoomSurvivalService.notify

MonetizationService.init({
	grantCoins = function(plr: Player, amt: number, itemSku: string?)
		DataProfileService.addCoins(plr, amt, 1, Enum.AnalyticsEconomyTransactionType.IAP.Name, itemSku)
		ToyRoomSurvivalService.refresh(plr)
	end,
	saveNow = function(plr: Player)
		task.spawn(DataProfileService.savePlayer, plr.UserId, false)
	end,
	distractCat = function(plr: Player): boolean
		if not ToyRoomSurvivalService.canDistractCat(plr) then
			return false
		end
		return ToyRoomSurvivalService.distractCat(4, nil)
	end,
	canDistractCat = ToyRoomSurvivalService.canDistractCat,
	notify = notify,
	hasPurchase = DataProfileService.hasPurchase,
	recordPurchase = DataProfileService.recordPurchase,
	isLoaded = DataProfileService.isLoaded,
	canPersistPurchase = function(plr: Player): boolean
		return not DataProfileService.hasStore() or DataProfileService.isPersistent(plr)
	end,
	refresh = ToyRoomSurvivalService.refresh,
	onPassUnlocked = function(plr: Player, passKey: string)
		if passKey == "golden_clip" then
			DataProfileService.grantSkin(plr, "golden_clip")
		end
		ToyRoomSurvivalService.refresh(plr)
	end,
	langOf = ToyRoomSurvivalService.langOf,
})
ToyRoomSurvivalService.init(mapFolder, { stateSync = syncR, toastNotify = toastR, fxCue = fxR })

local playerConns: { [number]: { RBXScriptConnection } } = {}

local function clearConns(userId: number)
	local list = playerConns[userId]
	if list then
		for _, c in ipairs(list) do
			c:Disconnect()
		end
		playerConns[userId] = nil
	end
end

local function onJoin(plr: Player)
	clearConns(plr.UserId)
	DataProfileService.loadPlayer(plr)
	if plr.Parent == nil then
		DataProfileService.cleanupPlayer(plr.UserId)
		return
	end
	MonetizationService.preloadPlayerPasses(plr)
	ToyRoomSurvivalService.onPlayerAdded(plr)
	-- Gắn CharacterAdded SAU khi loadPlayer & onPlayerAdded hoàn tất để tránh race pstate == nil
	local conns: { RBXScriptConnection } = {}
	playerConns[plr.UserId] = conns
	table.insert(
		conns,
		plr.CharacterAdded:Connect(function()
			task.wait(0.15)
			if plr.Parent ~= nil then
				ToyRoomSurvivalService.onCharacterAdded(plr)
			end
		end)
	)
end

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onJoin, p)
end
Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(function(plr: Player)
	clearConns(plr.UserId)
	ToyRoomSurvivalService.onPlayerRemoving(plr.UserId)
	AnalyticsManager.cleanupPlayer(plr.UserId)
	LeaderboardService.cleanupPlayer(plr.UserId)
	MonetizationService.cleanupPlayer(plr.UserId)
	DataProfileService.cleanupPlayer(plr.UserId)
	SecurityGuard.cleanupPlayer(plr.UserId)
end)

grappleR.OnServerEvent:Connect(function(plr: Player)
	if SecurityGuard.checkRateLimit(plr, "grapple", 0.3, 4) then
		ToyRoomSurvivalService.handleGrapple(plr)
	end
end)

bandR.OnServerEvent:Connect(function(plr: Player)
	if SecurityGuard.checkRateLimit(plr, "band", 0.3, 3) then
		ToyRoomSurvivalService.handleFireRubberband(plr)
	end
end)

collectR.OnServerEvent:Connect(function(plr: Player)
	if SecurityGuard.checkRateLimit(plr, "collect", 0.25, 5) then
		ToyRoomSurvivalService.handleCollectOrBuild(plr)
	end
end)

enterGameR.OnServerEvent:Connect(function(plr: Player)
	if SecurityGuard.checkRateLimit(plr, "enter", 0.5, 3) then
		ToyRoomSurvivalService.handleEnterGame(plr)
	end
end)

local function skinById(id: string): GameConfig.SkinSpec?
	for _, s in ipairs(GameConfig.SKINS) do
		if s.id == id then
			return s
		end
	end
	return nil
end

shopR.OnServerEvent:Connect(function(plr: Player, actRaw: unknown, argRaw: unknown)
	if not SecurityGuard.checkRateLimit(plr, "shop", 0.25, 5) then
		return
	end
	if not SecurityGuard.isSafeShortString(actRaw, 24) or not DataProfileService.isLoaded(plr) then
		return
	end
	local act = actRaw :: string
	local arg = if SecurityGuard.isSafeShortString(argRaw, 32) then argRaw :: string else ""
	local res: DataProfileService.ActionResult? = nil
	if act == "upgrade" and arg ~= "" then
		res = DataProfileService.buyUpgrade(plr, arg)
	elseif act == "daily" then
		res = DataProfileService.claimDaily(plr)
	elseif act == "quest" and arg ~= "" then
		res = DataProfileService.claimQuest(plr, arg)
	elseif act == "code" and arg ~= "" then
		res = DataProfileService.redeemCode(plr, arg)
	elseif act == "skin" and arg ~= "" then
		local spec = skinById(arg)
		local hasPass = spec ~= nil and spec.passKey ~= nil and MonetizationService.hasGamepass(plr, spec.passKey :: string)
		res = DataProfileService.buyOrEquipSkin(plr, arg, hasPass)
		if res and res.ok then
			ToyRoomSurvivalService.applyBackpack(plr)
		end
	end
	if res then
		ToyRoomSurvivalService.notifyResult(plr, res.key, res.args, res.nameEn, res.nameVi)
		ToyRoomSurvivalService.refresh(plr)
	end
end)

monR.OnServerEvent:Connect(function(plr: Player, kindRaw: unknown, keyRaw: unknown)
	if not SecurityGuard.checkRateLimit(plr, "mon", 0.5, 3) then
		return
	end
	if SecurityGuard.isSafeShortString(kindRaw, 16) and SecurityGuard.isSafeShortString(keyRaw, 32) then
		MonetizationService.handleRequest(plr, kindRaw :: string, keyRaw :: string)
	end
end)

langR.OnServerEvent:Connect(function(plr: Player, langRaw: unknown)
	if not SecurityGuard.checkRateLimit(plr, "lang", 0.3, 4) then
		return
	end
	if langRaw == "en" or langRaw == "vi" then
		ToyRoomSurvivalService.setLanguage(plr, langRaw :: "en" | "vi")
	end
end)

gfxR.OnServerEvent:Connect(function(plr: Player, levelRaw: unknown)
	if not SecurityGuard.checkRateLimit(plr, "gfx", 0.25, 5) then
		return
	end
	if not DataProfileService.isLoaded(plr) then
		return
	end
	if levelRaw == 1 or levelRaw == 2 or levelRaw == 3 then
		ToyRoomSurvivalService.setGraphicsQuality(plr, levelRaw :: number)
	end
end)

RunService.Heartbeat:Connect(function(dt: number)
	ToyRoomSurvivalService.heartbeat(math.min(dt, 0.1))
end)

game:BindToClose(function()
	DataProfileService.saveAllActive()
	DataProfileService.waitForSaves(25)
end)
