--!strict
-- src/server/AnalyticsManager.luau
-- Theo dõi phễu tân thủ 4 bước & dòng chảy Xu Nút Áo qua AnalyticsService (100% pcall, tự bỏ qua êm trong Studio).

local RunService = game:GetService("RunService")

export type OnboardingStep = "JoinedToyRoom" | "FirstGrappleHook" | "CollectedFirstPart" | "EscapedToKitchen"

local AnalyticsManager = {}

local IS_STUDIO = RunService:IsStudio()
local CURRENCY_NAME = "ButtonCoins"

local STEP_INDEX: { [OnboardingStep]: number } = {
	JoinedToyRoom = 1,
	FirstGrappleHook = 2,
	CollectedFirstPart = 3,
	EscapedToKitchen = 4,
}

local analyticsSvc: AnalyticsService? = nil
do
	local ok, svc = pcall(function(): AnalyticsService
		return game:GetService("AnalyticsService")
	end)
	if ok then
		analyticsSvc = svc
	end
end

local sentSteps: { [number]: { [OnboardingStep]: boolean } } = {}

function AnalyticsManager.logOnboardingStep(plr: Player, step: OnboardingStep)
	local stepNum = STEP_INDEX[step]
	if stepNum == nil or plr.Parent == nil then
		return
	end
	local uid = plr.UserId
	local bucket = sentSteps[uid]
	if not bucket then
		bucket = {}
		sentSteps[uid] = bucket
	end
	if bucket[step] then
		return
	end
	bucket[step] = true

	if IS_STUDIO or not analyticsSvc then
		return
	end
	local svc = analyticsSvc :: AnalyticsService
	pcall(function()
		svc:LogOnboardingFunnelStepEvent(plr, stepNum, step)
	end)
end

function AnalyticsManager.logEconomy(
	plr: Player,
	flowType: Enum.AnalyticsEconomyFlowType,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
)
	if IS_STUDIO or not analyticsSvc or plr.Parent == nil then
		return
	end
	local cleanAmount = math.floor(amount)
	if cleanAmount <= 0 then
		return
	end
	local cleanBalance = math.max(0, math.floor(endingBalance))
	local svc = analyticsSvc :: AnalyticsService
	pcall(function()
		svc:LogEconomyEvent(plr, flowType, CURRENCY_NAME, cleanAmount, cleanBalance, transactionType, itemSku)
	end)
end

function AnalyticsManager.logCoinSource(plr: Player, amount: number, endingBalance: number, transactionType: string, itemSku: string?)
	AnalyticsManager.logEconomy(plr, Enum.AnalyticsEconomyFlowType.Source, amount, endingBalance, transactionType, itemSku)
end

function AnalyticsManager.logCoinSink(plr: Player, amount: number, endingBalance: number, transactionType: string, itemSku: string?)
	AnalyticsManager.logEconomy(plr, Enum.AnalyticsEconomyFlowType.Sink, amount, endingBalance, transactionType, itemSku)
end

function AnalyticsManager.cleanupPlayer(userId: number)
	sentSteps[userId] = nil
end

return AnalyticsManager
