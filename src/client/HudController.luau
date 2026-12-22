--!strict
-- src/client/HudController.luau
-- Giao diện tươi sáng PC & Mobile (<=392px) có nút [E]/[F]/[R], Help Modal & Shop song ngữ đầy đủ

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))

local EffectsAndAudioController = require(script.Parent:WaitForChild("EffectsAndAudioController"))

type StatePayload = GameTypes.StatePayload
type Lang = Localization.Lang

export type ClientRemotes = {
	grappleHook: RemoteEvent,
	fireRubberband: RemoteEvent,
	collectPart: RemoteEvent,
	shopAction: RemoteEvent,
	monetizeRequest: RemoteEvent,
	setLanguage: RemoteEvent,
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
}

local HudController = {}

local function corner(p: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function stroke(p: GuiObject, col: Color3, thick: number)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.Parent = p
end

local function addTextLimit(obj: GuiObject, minSz: number, maxSz: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSz
	tc.MaxTextSize = maxSz
	tc.Parent = obj
end

local function mkBtn(parent: Instance, name: string, txt: string, size: UDim2, pos: UDim2, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(248, 250, 252)
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.Text = txt
	b.Parent = parent
	corner(b, 8)
	addTextLimit(b, 9, 14)
	return b
end

function HudController.init(remotes: ClientRemotes)
	local plr = Players.LocalPlayer
	local lang: Lang = Localization.detectLang(plr.LocaleId)
	remotes.setLanguage:FireServer(lang)

	local gui = Instance.new("ScreenGui")
	gui.Name = "ToyRoomHUD"
	gui.ResetOnSpawn = false
	gui.Parent = plr:WaitForChild("PlayerGui")

	local top = Instance.new("Frame")
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.new(0.96, 0, 0, 44)
	top.BackgroundColor3 = Color3.fromRGB(255, 251, 235)
	top.BackgroundTransparency = 0.05
	top.Parent = gui
	corner(top, 12)
	stroke(top, Color3.fromRGB(245, 158, 11), 2)
	local tmax = Instance.new("UISizeConstraint")
	tmax.MaxSize = Vector2.new(780, 48)
	tmax.Parent = top

	local lblStatus = Instance.new("TextLabel")
	lblStatus.Size = UDim2.new(0.36, -6, 1, -8)
	lblStatus.Position = UDim2.new(0, 8, 0, 4)
	lblStatus.BackgroundTransparency = 1
	lblStatus.TextColor3 = Color3.fromRGB(15, 23, 42)
	lblStatus.Font = Enum.Font.GothamBold
	lblStatus.TextScaled = true
	lblStatus.TextXAlignment = Enum.TextXAlignment.Left
	lblStatus.Text = "PARTS 0/4"
	lblStatus.Parent = top
	addTextLimit(lblStatus, 9, 14)

	local lblCoins = Instance.new("TextLabel")
	lblCoins.Size = UDim2.new(0.28, 0, 1, -8)
	lblCoins.Position = UDim2.new(0.36, 0, 0, 4)
	lblCoins.BackgroundTransparency = 1
	lblCoins.TextColor3 = Color3.fromRGB(180, 83, 9)
	lblCoins.Font = Enum.Font.GothamBold
	lblCoins.TextScaled = true
	lblCoins.Text = "260 Xu | 100 HP"
	lblCoins.Parent = top
	addTextLimit(lblCoins, 9, 13)

	local btnLang = mkBtn(top, "LangBtn", string.upper(lang), UDim2.new(0.08, -2, 0, 30), UDim2.new(0.64, 0, 0, 7), Color3.fromRGB(51, 65, 85))
	local btnSfx = mkBtn(top, "SfxBtn", Localization.t(lang, "btn_sfx_on"), UDim2.new(0.08, -2, 0, 30), UDim2.new(0.72, 2, 0, 7), Color3.fromRGB(51, 65, 85))
	local btnHelp = mkBtn(top, "HelpBtn", "?", UDim2.new(0.06, -2, 0, 30), UDim2.new(0.80, 4, 0, 7), Color3.fromRGB(71, 85, 105))
	local btnShop = mkBtn(top, "ShopBtn", Localization.t(lang, "btn_shop"), UDim2.new(0.13, -8, 0, 30), UDim2.new(0.87, 2, 0, 7), Color3.fromRGB(22, 163, 74))

	local banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 58)
	banner.Size = UDim2.new(0.92, 0, 0, 28)
	banner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	banner.BackgroundTransparency = 0.2
	banner.TextColor3 = Color3.fromRGB(254, 240, 138)
	banner.Font = Enum.Font.GothamMedium
	banner.TextScaled = true
	banner.Text = ""
	banner.Parent = gui
	corner(banner, 8)
	addTextLimit(banner, 9, 13)
	local bmax = Instance.new("UISizeConstraint")
	bmax.MaxSize = Vector2.new(640, 32)
	bmax.Parent = banner

	local toast = Instance.new("TextLabel")
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 92)
	toast.Size = UDim2.new(0.88, 0, 0, 28)
	toast.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
	toast.TextColor3 = Color3.fromRGB(255, 255, 255)
	toast.Font = Enum.Font.GothamBold
	toast.TextScaled = true
	toast.Visible = false
	toast.Parent = gui
	corner(toast, 8)
	addTextLimit(toast, 9, 13)
	local toastMax = Instance.new("UISizeConstraint")
	toastMax.MaxSize = Vector2.new(480, 32)
	toastMax.Parent = toast

	local toastSeq = 0
	local function showToast(msg: string)
		toastSeq += 1
		local mySeq = toastSeq
		toast.Text = msg
		toast.Visible = true
		task.delay(2.8, function()
			if toastSeq == mySeq then
				toast.Visible = false
			end
		end)
	end

	local dock = Instance.new("Frame")
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -12)
	dock.Size = UDim2.new(0.96, 0, 0, 56)
	dock.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	dock.BackgroundTransparency = 0.12
	dock.Parent = gui
	corner(dock, 14)
	stroke(dock, Color3.fromRGB(250, 204, 21), 1.5)
	local dmax = Instance.new("UISizeConstraint")
	dmax.MaxSize = Vector2.new(600, 62)
	dmax.Parent = dock

	local btnGrapple = mkBtn(dock, "GrappleBtn", Localization.t(lang, "btn_grapple"), UDim2.new(0.31, 0, 0, 42), UDim2.new(0.02, 0, 0, 7), Color3.fromRGB(217, 119, 6))
	local btnBand = mkBtn(dock, "BandBtn", Localization.t(lang, "btn_band"), UDim2.new(0.31, 0, 0, 42), UDim2.new(0.345, 0, 0, 7), Color3.fromRGB(147, 51, 234))
	local btnGrab = mkBtn(dock, "GrabBtn", Localization.t(lang, "btn_grab"), UDim2.new(0.31, 0, 0, 42), UDim2.new(0.67, 0, 0, 7), Color3.fromRGB(22, 163, 74))

	local function fireGrapple()
		remotes.grappleHook:FireServer()
		EffectsAndAudioController.playTone(1.5, 0.25)
	end
	local function fireBand()
		remotes.fireRubberband:FireServer()
		EffectsAndAudioController.playTone(1.15, 0.28)
	end
	local function fireGrab()
		remotes.collectPart:FireServer()
		EffectsAndAudioController.playTone(1.75, 0.25)
	end

	btnGrapple.MouseButton1Click:Connect(fireGrapple)
	btnBand.MouseButton1Click:Connect(fireBand)
	btnGrab.MouseButton1Click:Connect(fireGrab)

	UserInputService.InputBegan:Connect(function(inp: InputObject, gp: boolean)
		if gp then
			return
		end
		if inp.KeyCode == Enum.KeyCode.E then
			fireGrapple()
		elseif inp.KeyCode == Enum.KeyCode.F then
			fireBand()
		elseif inp.KeyCode == Enum.KeyCode.R then
			fireGrab()
		end
	end)

	-- Shop modal (song ngữ + cấp độ/giá + GamePasses & DevProducts + tiến độ quest)
	local shop = Instance.new("Frame")
	shop.AnchorPoint = Vector2.new(0.5, 0.5)
	shop.Position = UDim2.new(0.5, 0, 0.5, 0)
	shop.Size = UDim2.new(0.92, 0, 0, 330)
	shop.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	shop.Visible = false
	shop.Parent = gui
	corner(shop, 14)
	stroke(shop, Color3.fromRGB(250, 204, 21), 2)
	local smax = Instance.new("UISizeConstraint")
	smax.MaxSize = Vector2.new(440, 348)
	smax.Parent = shop

	local shopHeader = Instance.new("TextLabel")
	shopHeader.Size = UDim2.new(0.7, 0, 0, 30)
	shopHeader.Position = UDim2.new(0, 14, 0, 8)
	shopHeader.BackgroundTransparency = 1
	shopHeader.TextColor3 = Color3.fromRGB(250, 204, 21)
	shopHeader.Font = Enum.Font.GothamBold
	shopHeader.TextScaled = true
	shopHeader.TextXAlignment = Enum.TextXAlignment.Left
	shopHeader.Text = Localization.t(lang, "btn_shop")
	shopHeader.Parent = shop
	addTextLimit(shopHeader, 11, 16)

	local closeShop = mkBtn(shop, "CloseShop", Localization.t(lang, "btn_close"), UDim2.new(0, 74, 0, 28), UDim2.new(1, -84, 0, 10), Color3.fromRGB(220, 38, 38))
	closeShop.MouseButton1Click:Connect(function()
		shop.Visible = false
	end)

	local listScroll = Instance.new("ScrollingFrame")
	listScroll.Size = UDim2.new(1, -24, 0, 182)
	listScroll.Position = UDim2.new(0, 12, 0, 46)
	listScroll.BackgroundTransparency = 1
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 400)
	listScroll.ScrollBarThickness = 4
	listScroll.Parent = shop
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 6)
	ll.Parent = listScroll

	local upgButtons: { [string]: { btn: TextButton, nameEn: string, nameVi: string, baseCost: number, stepCost: number, maxLevel: number } } = {}
	for _, upg in ipairs(GameConfig.F2P_UPGRADES) do
		local ub = mkBtn(listScroll, "Upg_" .. upg.id, upg.nameEn, UDim2.new(1, -8, 0, 34), UDim2.new(0, 0, 0, 0), Color3.fromRGB(30, 41, 59))
		local uIdCopy = upg.id
		ub.MouseButton1Click:Connect(function()
			remotes.shopAction:FireServer("upgrade", uIdCopy)
		end)
		upgButtons[upg.id] = { btn = ub, nameEn = upg.nameEn, nameVi = upg.nameVi, baseCost = upg.baseCost, stepCost = upg.stepCost, maxLevel = upg.maxLevel }
	end
	for passKey, spec in pairs(MonetizationConfig.GAMEPASSES) do
		local pb = mkBtn(listScroll, "Pass_" .. passKey, "PASS: " .. spec.nameEn .. " (" .. tostring(spec.priceRobux) .. " R$)", UDim2.new(1, -8, 0, 34), UDim2.new(0, 0, 0, 0), Color3.fromRGB(180, 83, 9))
		pb.MouseButton1Click:Connect(function()
			remotes.monetizeRequest:FireServer("gamepass", passKey)
		end)
	end
	for prodKey, prodSpec in pairs(MonetizationConfig.DEV_PRODUCTS) do
		local db = mkBtn(listScroll, "Prod_" .. prodKey, prodSpec.nameEn .. " (" .. tostring(prodSpec.priceRobux) .. " R$)", UDim2.new(1, -8, 0, 34), UDim2.new(0, 0, 0, 0), Color3.fromRGB(14, 116, 144))
		db.MouseButton1Click:Connect(function()
			remotes.monetizeRequest:FireServer("product", prodKey)
		end)
	end

	local codeBox = Instance.new("TextBox")
	codeBox.Size = UDim2.new(0.62, 0, 0, 32)
	codeBox.Position = UDim2.new(0, 12, 1, -82)
	codeBox.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	codeBox.TextColor3 = Color3.fromRGB(248, 250, 252)
	codeBox.PlaceholderText = "TINYROOM13 / PAPERCLIP"
	codeBox.Text = ""
	codeBox.Font = Enum.Font.Gotham
	codeBox.TextSize = 13
	codeBox.Parent = shop
	corner(codeBox, 8)
	local btnRedeem = mkBtn(shop, "RedeemBtn", Localization.t(lang, "btn_redeem"), UDim2.new(0.32, 0, 0, 32), UDim2.new(0.65, 0, 1, -82), Color3.fromRGB(22, 163, 74))
	btnRedeem.MouseButton1Click:Connect(function()
		if #codeBox.Text > 0 then
			remotes.shopAction:FireServer("code", codeBox.Text)
			codeBox.Text = ""
		end
	end)
	local btnDaily = mkBtn(shop, "DailyBtn", "DAILY LOGIN", UDim2.new(0.46, 0, 0, 32), UDim2.new(0, 12, 1, -42), Color3.fromRGB(37, 99, 235))
	btnDaily.MouseButton1Click:Connect(function()
		remotes.shopAction:FireServer("daily", "")
	end)
	local btnQuest = mkBtn(shop, "QuestBtn", "DAILY QUEST (0/2)", UDim2.new(0.46, 0, 0, 32), UDim2.new(0.51, 0, 1, -42), Color3.fromRGB(147, 51, 234))
	btnQuest.MouseButton1Click:Connect(function()
		remotes.shopAction:FireServer("quest", "")
	end)

	-- Help Modal song ngữ EN/VI
	local helpModal = Instance.new("Frame")
	helpModal.Name = "helpModal"
	helpModal.AnchorPoint = Vector2.new(0.5, 0.5)
	helpModal.Position = UDim2.new(0.5, 0, 0.5, 0)
	helpModal.Size = UDim2.new(0.9, 0, 0, 210)
	helpModal.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	helpModal.Visible = false
	helpModal.Parent = gui
	corner(helpModal, 14)
	stroke(helpModal, Color3.fromRGB(250, 204, 21), 2)
	local hmax = Instance.new("UISizeConstraint")
	hmax.MaxSize = Vector2.new(430, 230)
	hmax.Parent = helpModal

	local helpText = Instance.new("TextLabel")
	helpText.Size = UDim2.new(1, -24, 1, -54)
	helpText.Position = UDim2.new(0, 12, 0, 12)
	helpText.BackgroundTransparency = 1
	helpText.TextColor3 = Color3.fromRGB(226, 232, 240)
	helpText.Font = Enum.Font.Gotham
	helpText.TextWrapped = true
	helpText.TextSize = 13
	helpText.TextYAlignment = Enum.TextYAlignment.Top
	helpText.Text = Localization.t(lang, "help_body")
	helpText.Parent = helpModal

	local btnCloseHelp = mkBtn(helpModal, "CloseHelp", Localization.t(lang, "btn_close"), UDim2.new(0, 96, 0, 32), UDim2.new(0.5, -48, 1, -42), Color3.fromRGB(51, 65, 85))
	btnCloseHelp.MouseButton1Click:Connect(function()
		helpModal.Visible = false
	end)

	local lastState: StatePayload? = nil
	local function refreshShop(st: StatePayload)
		shopHeader.Text = Localization.t(lang, "btn_shop")
		closeShop.Text = Localization.t(lang, "btn_close")
		btnRedeem.Text = Localization.t(lang, "btn_redeem")
		if st.playerData.dailyQuestClaimed then
			btnQuest.Text = if lang == "vi" then "NHIỆM VỤ (ĐÃ NHẬN)" else "QUEST (CLAIMED)"
		else
			btnQuest.Text = (if lang == "vi" then "NHIỆM VỤ (" else "DAILY QUEST (") .. tostring(st.playerData.dailyQuestProgress) .. "/" .. tostring(st.playerData.dailyQuestGoal) .. ")"
		end
		for uId, info in pairs(upgButtons) do
			local lvl = st.playerData.upgrades[uId] or 0
			local label = if lang == "vi" then info.nameVi else info.nameEn
			if lvl >= info.maxLevel then
				info.btn.Text = label .. " [MAX]"
			else
				info.btn.Text = label .. " Lv." .. tostring(lvl) .. "/" .. tostring(info.maxLevel) .. " · " .. tostring(info.baseCost + lvl * info.stepCost) .. " Xu"
			end
		end
	end

	btnShop.MouseButton1Click:Connect(function()
		helpModal.Visible = false
		shop.Visible = not shop.Visible
	end)
	btnHelp.MouseButton1Click:Connect(function()
		shop.Visible = false
		helpModal.Visible = not helpModal.Visible
	end)
	btnSfx.MouseButton1Click:Connect(function()
		local nxt = not EffectsAndAudioController.isSfxEnabled()
		EffectsAndAudioController.setSfxEnabled(nxt)
		btnSfx.Text = if nxt then Localization.t(lang, "btn_sfx_on") else Localization.t(lang, "btn_sfx_off")
	end)
	btnLang.MouseButton1Click:Connect(function()
		lang = if lang == "en" then "vi" else "en"
		btnLang.Text = string.upper(lang)
		btnShop.Text = Localization.t(lang, "btn_shop")
		btnGrapple.Text = Localization.t(lang, "btn_grapple")
		btnBand.Text = Localization.t(lang, "btn_band")
		btnGrab.Text = Localization.t(lang, "btn_grab")
		helpText.Text = Localization.t(lang, "help_body")
		btnCloseHelp.Text = Localization.t(lang, "btn_close")
		if lastState then
			refreshShop(lastState)
		end
		remotes.setLanguage:FireServer(lang)
	end)

	remotes.stateSync.OnClientEvent:Connect(function(payload: unknown)
		local st = payload :: StatePayload
		lastState = st
		local vacTxt = if st.vacuumActive then ("VACUUM " .. tostring(st.phaseTimer) .. "s!") else ("Vac " .. tostring(st.phaseTimer) .. "s")
		lblStatus.Text = "PARTS " .. tostring(st.collectedCount) .. "/" .. tostring(st.totalParts) .. " · " .. vacTxt
		lblCoins.Text = tostring(st.playerData.coins) .. " Xu | " .. tostring(st.playerData.hp) .. " HP"
		banner.Text = if lang == "vi" then st.bannerVi else st.bannerEn
		refreshShop(st)
	end)

	remotes.toastNotify.OnClientEvent:Connect(function(msg: unknown)
		if type(msg) == "string" then
			showToast(msg :: string)
		end
	end)
end

return HudController
