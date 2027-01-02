--!strict
-- src/client/init.client.luau
-- Khởi chạy Client cho Game 13: Micro-World: Toy Room

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteNames = require(Shared:WaitForChild("RemoteNames"))
local HudController = require(script:WaitForChild("HudController"))

local rf = ReplicatedStorage:WaitForChild(RemoteNames.FOLDER_NAME)
local function wr(name: string): RemoteEvent
	return rf:WaitForChild(name) :: RemoteEvent
end

HudController.init({
	grappleHook = wr(RemoteNames.GRAPPLE_HOOK),
	fireRubberband = wr(RemoteNames.FIRE_RUBBERBAND),
	collectPart = wr(RemoteNames.COLLECT_PART),
	enterGame = wr(RemoteNames.ENTER_GAME),
	shopAction = wr(RemoteNames.SHOP_ACTION),
	monetizeRequest = wr(RemoteNames.MONETIZE_REQUEST),
	setLanguage = wr(RemoteNames.SET_LANGUAGE),
	setGraphics = wr(RemoteNames.SET_GRAPHICS),
	stateSync = wr(RemoteNames.STATE_SYNC),
	toastNotify = wr(RemoteNames.TOAST_NOTIFY),
	fxCue = wr(RemoteNames.FX_CUE),
})
