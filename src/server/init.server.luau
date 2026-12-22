--!strict
-- src/server/init.server.luau
-- Khởi chạy Server cho Game 13: Micro-World: Toy Room

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteNames = require(Shared:WaitForChild("RemoteNames"))

local DataProfileService = require(script:WaitForChild("DataProfileService"))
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
local shopR = mkR(RemoteNames.SHOP_ACTION)
local monR = mkR(RemoteNames.MONETIZE_REQUEST)
local langR = mkR(RemoteNames.SET_LANGUAGE)
local syncR = mkR(RemoteNames.STATE_SYNC)
local toastR = mkR(RemoteNames.TOAST_NOTIFY)

local mapFolder = MapBuilder.ensureMapBuilt()
DataProfileService.init()
MonetizationService.init({
	grantCoins = function(plr: Player, amt: number)
		DataProfileService.addCoins(plr, amt, false)
	end,
	distractCat = function()
		ToyRoomSurvivalService.distractCat(4)
	end,
	notify = function(plr: Player, msg: string)
		toastR:FireClient(plr, msg)
	end,
})
ToyRoomSurvivalService.init(mapFolder, { stateSync = syncR, toastNotify = toastR })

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
	local conns: { RBXScriptConnection } = {}
	playerConns[plr.UserId] = conns
	table.insert(conns, plr.CharacterAdded:Connect(function()
		task.wait(0.15)
		if plr.Parent ~= nil then
			ToyRoomSurvivalService.onCharacterAdded(plr)
		end
	end))
	DataProfileService.loadPlayer(plr)
	MonetizationService.preloadPlayerPasses(plr)
	ToyRoomSurvivalService.onPlayerAdded(plr)
end

for _, p in ipairs(Players:GetPlayers()) do
	onJoin(p)
end
Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(function(plr: Player)
	clearConns(plr.UserId)
	ToyRoomSurvivalService.onPlayerRemoving(plr.UserId)
	MonetizationService.cleanupPlayer(plr.UserId)
	DataProfileService.cleanupPlayer(plr.UserId)
	SecurityGuard.cleanupPlayer(plr.UserId)
end)

grappleR.OnServerEvent:Connect(function(plr: Player)
	if not SecurityGuard.checkRateLimit(plr, "grapple", 0.3, 4) then
		return
	end
	ToyRoomSurvivalService.handleGrapple(plr)
end)

bandR.OnServerEvent:Connect(function(plr: Player)
	if not SecurityGuard.checkRateLimit(plr, "band", 0.3, 3) then
		return
	end
	ToyRoomSurvivalService.handleFireRubberband(plr)
end)

collectR.OnServerEvent:Connect(function(plr: Player)
	if not SecurityGuard.checkRateLimit(plr, "collect", 0.25, 5) then
		return
	end
	ToyRoomSurvivalService.handleCollectOrBuild(plr)
end)

shopR.OnServerEvent:Connect(function(plr: Player, actRaw: unknown, argRaw: unknown)
	if not SecurityGuard.checkRateLimit(plr, "shop", 0.25, 5) then
		return
	end
	if not SecurityGuard.isSafeShortString(actRaw, 24) then
		return
	end
	local act = actRaw :: string
	if act == "upgrade" and SecurityGuard.isSafeShortString(argRaw, 32) then
		local _ok, msg = DataProfileService.buyUpgrade(plr, argRaw :: string)
		toastR:FireClient(plr, msg)
	elseif act == "daily" then
		local ok, rew = DataProfileService.claimDaily(plr)
		toastR:FireClient(plr, if ok then ("Daily: +" .. tostring(rew) .. " Coins") else "Already claimed.")
	elseif act == "quest" then
		local ok, rew = DataProfileService.claimQuest(plr)
		toastR:FireClient(plr, if ok then ("Quest: +" .. tostring(rew) .. " Coins") else "Quest incomplete.")
	elseif act == "code" and SecurityGuard.isSafeShortString(argRaw, 24) then
		local ok, rew = DataProfileService.redeemCode(plr, argRaw :: string)
		toastR:FireClient(plr, if ok then ("Code: +" .. tostring(rew) .. " Coins") else "Invalid/used code.")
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

RunService.Heartbeat:Connect(function(dt: number)
	ToyRoomSurvivalService.heartbeat(dt)
end)

game:BindToClose(function()
	DataProfileService.saveAllActive()
end)
