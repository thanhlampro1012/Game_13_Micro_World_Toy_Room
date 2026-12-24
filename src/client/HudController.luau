--!strict
-- src/client/HudController.luau
-- HUD song ngữ PC & Mobile (Pha 4.1): bố cục do HudLayout tính (≤392px vẫn bấm được [E]/[F]/[R]),
-- thanh tiếng ồn + trạng thái Mèo Boss, cửa hàng nhiều mục (nhiệm vụ, quà ngày, nâng cấp,
-- trang phục, Robux, thành tựu, mã quà) và hiệu ứng FxCue từ server.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local Progression = require(Shared:WaitForChild("Progression"))

local Effects = require(script.Parent:WaitForChild("EffectsAndAudioController"))
local HudLayout = require(script.Parent:WaitForChild("HudLayout"))
local WaypointController = require(script.Parent:WaitForChild("WaypointController"))

type StatePayload = GameTypes.StatePayload
type FxCue = GameTypes.FxCue
type Lang = Localization.Lang
type Rect = HudLayout.Rect

export type ClientRemotes = {
	grappleHook: RemoteEvent,
	fireRubberband: RemoteEvent,
	collectPart: RemoteEvent,
	enterGame: RemoteEvent,
	shopAction: RemoteEvent,
	monetizeRequest: RemoteEvent,
	setLanguage: RemoteEvent,
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
	fxCue: RemoteEvent,
}

local HudController = {}

-- Bảng màu: chữ trắng trên nền tối đủ tương phản (≥ 4.5:1)
local COL = {
	panel = Color3.fromRGB(15, 23, 42),
	panel2 = Color3.fromRGB(30, 41, 59),
	cream = Color3.fromRGB(255, 251, 235),
	ink = Color3.fromRGB(15, 23, 42),
	gold = Color3.fromRGB(250, 204, 21),
	white = Color3.fromRGB(248, 250, 252),
	muted = Color3.fromRGB(203, 213, 225),
	amber = Color3.fromRGB(180, 83, 9),
	purple = Color3.fromRGB(126, 34, 206),
	green = Color3.fromRGB(21, 128, 61),
	blue = Color3.fromRGB(29, 78, 216),
	red = Color3.fromRGB(185, 28, 28),
	slate = Color3.fromRGB(51, 65, 85),
	teal = Color3.fromRGB(15, 118, 110),
	gray = Color3.fromRGB(71, 85, 105),
}

local function corner(p: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function stroke(p: GuiObject, col: Color3, thick: number)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function textLimit(obj: GuiObject, minSz: number, maxSz: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSz
	tc.MaxTextSize = maxSz
	tc.Parent = obj
end

local function place(obj: GuiObject, r: Rect)
	obj.Position = UDim2.fromOffset(r.x, r.y)
	obj.Size = UDim2.fromOffset(r.w, r.h)
end

local function mkLabel(parent: Instance, name: string, color: Color3, font: Enum.Font, maxSz: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextColor3 = color
	l.Font = font
	l.TextScaled = true
	l.Text = ""
	l.Parent = parent
	textLimit(l, 9, maxSz)
	return l
end

local function mkBtn(parent: Instance, name: string, bg: Color3, maxSz: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = bg
	b.TextColor3 = COL.white
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.AutoButtonColor = true
	b.Text = ""
	b.Parent = parent
	corner(b, 10)
	textLimit(b, 10, maxSz)
	return b
end

local function rowFrame(parent: Instance, order: number, height: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Row" .. tostring(order)
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -6, 0, height)
	f.BackgroundColor3 = COL.panel2
	f.Parent = parent
	corner(f, 10)
	return f
end

type Row = { frame: Frame, label: TextLabel, button: TextButton }

local function mkRow(parent: Instance, order: number, btnColor: Color3): Row
	local f = rowFrame(parent, order, 48)
	local l = mkLabel(f, "Label", COL.white, Enum.Font.GothamMedium, 14)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Position = UDim2.new(0, 10, 0, 4)
	l.Size = UDim2.new(0.62, -12, 1, -8)
	local b = mkBtn(f, "Action", btnColor, 14)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -4, 0.5, 0)
	b.Size = UDim2.new(0.38, -4, 0, 44)
	return { frame = f, label = l, button = b }
end

local function mkHeader(parent: Instance, order: number): TextLabel
	local l = mkLabel(parent, "Header" .. tostring(order), COL.gold, Enum.Font.GothamBold, 15)
	l.LayoutOrder = order
	l.Size = UDim2.new(1, -6, 0, 26)
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

local function nameOf(lang: Lang, en: string, vi: string): string
	return if lang == "vi" then vi else en
end

function HudController.init(remotes: ClientRemotes)
	local plr = Players.LocalPlayer
	local lang: Lang = Localization.detectLang(plr.LocaleId)
	remotes.setLanguage:FireServer(lang)
	local T = function(key: string): string
		return Localization.t(lang, key)
	end
	local F = function(key: string, args: { string | number }): string
		return Localization.fmt(lang, key, args)
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ToyRoomHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = plr:WaitForChild("PlayerGui")
	Effects.init(gui)

	-- ===== Thanh trên =====
	local top = Instance.new("Frame")
	top.Name = "TopBar"
	top.BackgroundColor3 = COL.cream
	top.BackgroundTransparency = 0.04
	top.Parent = gui
	corner(top, 12)
	stroke(top, COL.amber, 2)

	local lblStatus = mkLabel(top, "Status", COL.ink, Enum.Font.GothamBold, 15)
	lblStatus.TextXAlignment = Enum.TextXAlignment.Left
	local lblCoins = mkLabel(top, "Coins", COL.amber, Enum.Font.GothamBold, 15)
	lblCoins.TextXAlignment = Enum.TextXAlignment.Right
	local btnLang = mkBtn(top, "LangBtn", COL.slate, 14)
	local btnSfx = mkBtn(top, "SfxBtn", COL.slate, 14)
	local btnHelp = mkBtn(top, "HelpBtn", COL.gray, 16)
	local btnShop = mkBtn(top, "ShopBtn", COL.green, 15)
	local topBtns = { btnLang, btnSfx, btnHelp, btnShop }

	local shopDot = Instance.new("Frame")
	shopDot.Name = "RedDot"
	shopDot.AnchorPoint = Vector2.new(1, 0)
	shopDot.Position = UDim2.new(1, -3, 0, 3)
	shopDot.Size = UDim2.fromOffset(10, 10)
	shopDot.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	shopDot.BorderSizePixel = 0
	shopDot.Visible = false
	shopDot.ZIndex = 12
	shopDot.Parent = btnShop
	corner(shopDot, 99)
	stroke(shopDot, COL.white, 1.2)

	-- ===== Thanh tiếng ồn + trạng thái Mèo =====
	local noiseBg = Instance.new("Frame")
	noiseBg.Name = "NoiseMeter"
	noiseBg.BackgroundColor3 = COL.panel
	noiseBg.BackgroundTransparency = 0.15
	noiseBg.Parent = gui
	corner(noiseBg, 9)
	local noiseFill = Instance.new("Frame")
	noiseFill.Name = "Fill"
	noiseFill.BackgroundColor3 = COL.green
	noiseFill.Size = UDim2.fromScale(0, 1)
	noiseFill.Parent = noiseBg
	corner(noiseFill, 9)
	local noiseLbl = mkLabel(noiseBg, "Label", COL.white, Enum.Font.GothamBold, 12)
	noiseLbl.Size = UDim2.fromScale(1, 1)
	noiseLbl.ZIndex = 2

	local catLbl = mkLabel(gui, "CatStatus", COL.white, Enum.Font.GothamBold, 14)
	catLbl.BackgroundColor3 = COL.panel
	catLbl.BackgroundTransparency = 0.2
	corner(catLbl, 8)

	local banner = mkLabel(gui, "Banner", Color3.fromRGB(254, 240, 138), Enum.Font.GothamMedium, 14)
	banner.BackgroundColor3 = COL.panel
	banner.BackgroundTransparency = 0.2
	corner(banner, 8)

	local toast = mkLabel(gui, "Toast", COL.white, Enum.Font.GothamBold, 14)
	toast.BackgroundColor3 = COL.green
	toast.Visible = false
	toast.ZIndex = 5
	corner(toast, 8)

	local bigTitle = mkLabel(gui, "RoomTitle", COL.gold, Enum.Font.FredokaOne, 48)
	bigTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	bigTitle.Position = UDim2.fromScale(0.5, 0.38)
	bigTitle.Size = UDim2.new(0.9, 0, 0, 64)
	bigTitle.TextStrokeTransparency = 0.2
	bigTitle.TextTransparency = 1
	bigTitle.TextStrokeColor3 = COL.ink
	bigTitle.ZIndex = 6

	type ToastItem = { msg: string, color: Color3 }
	local toastQueue: { ToastItem } = {}
	local toastBusy = false
	local function pumpToast()
		if toastBusy then
			return
		end
		local item = table.remove(toastQueue, 1)
		if not item then
			toast.Visible = false
			return
		end
		toastBusy = true
		toast.Text = item.msg
		toast.BackgroundColor3 = item.color
		toast.Visible = true
		task.delay(if #toastQueue > 0 then 1.5 else 2.6, function()
			toastBusy = false
			pumpToast()
		end)
	end
	local function showToast(msg: string, color: Color3)
		local last = toastQueue[#toastQueue]
		if (last and last.msg == msg) or (toastBusy and toast.Text == msg and #toastQueue == 0) then
			return
		end
		table.insert(toastQueue, { msg = msg, color = color })
		while #toastQueue > 4 do
			table.remove(toastQueue, 1)
		end
		pumpToast()
	end

	local function showBigTitle(msg: string)
		bigTitle.Text = msg
		bigTitle.TextTransparency = 0
		bigTitle.TextStrokeTransparency = 0.2
		TweenService:Create(
			bigTitle,
			TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.6),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		):Play()
	end

	-- ===== 3 nút hành động (cảm ứng: cột phải trên nút nhảy · PC: dock đáy) =====
	type ActionBtn = { btn: TextButton, cdFill: Frame, cd: TextLabel, key: string, color: Color3 }
	local actions: { ActionBtn } = {}
	local actionDefs = {
		{ key = "btn_grapple", color = COL.amber },
		{ key = "btn_band", color = COL.purple },
		{ key = "btn_grab", color = COL.green },
	}
	for i, def in ipairs(actionDefs) do
		local b = mkBtn(gui, "Action" .. tostring(i), def.color, 16)
		b.ClipsDescendants = true
		stroke(b, COL.gold, 2)
		local cdFill = Instance.new("Frame")
		cdFill.Name = "CdFill"
		cdFill.AnchorPoint = Vector2.new(0, 1)
		cdFill.Position = UDim2.new(0, 0, 1, 0)
		cdFill.Size = UDim2.new(1, 0, 0, 0)
		cdFill.BackgroundColor3 = COL.ink
		cdFill.BackgroundTransparency = 0.52
		cdFill.BorderSizePixel = 0
		cdFill.Visible = false
		cdFill.ZIndex = 1
		cdFill.Parent = b
		corner(cdFill, 10)
		local cd = mkLabel(b, "Cooldown", COL.white, Enum.Font.GothamBold, 20)
		cd.Size = UDim2.fromScale(1, 1)
		cd.BackgroundColor3 = COL.ink
		cd.BackgroundTransparency = 0.55
		cd.ZIndex = 2
		cd.Visible = false
		corner(cd, 10)
		table.insert(actions, { btn = b, cdFill = cdFill, cd = cd, key = def.key, color = def.color })
	end

	local function fireGrapple()
		remotes.grappleHook:FireServer()
		Effects.playSwoosh(1.3)
	end
	local function fireBand()
		remotes.fireRubberband:FireServer()
		Effects.playTone(1.15, 0.28)
	end
	local function fireGrab()
		remotes.collectPart:FireServer()
		Effects.playTone(1.75, 0.25)
	end
	actions[1].btn.Activated:Connect(fireGrapple)
	actions[2].btn.Activated:Connect(fireBand)
	actions[3].btn.Activated:Connect(fireGrab)

	-- ===== Modal dùng chung (Cửa hàng / Trợ giúp) =====
	local modal = Instance.new("Frame")
	modal.Name = "Modal"
	modal.BackgroundColor3 = COL.panel
	modal.Visible = false
	modal.ZIndex = 10
	modal.Parent = gui
	corner(modal, 14)
	stroke(modal, COL.gold, 2)

	local modalTitle = mkLabel(modal, "Title", COL.gold, Enum.Font.GothamBold, 18)
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Position = UDim2.fromOffset(14, 8)
	modalTitle.Size = UDim2.new(1, -120, 0, 30)
	local btnClose = mkBtn(modal, "Close", COL.red, 14)
	btnClose.AnchorPoint = Vector2.new(1, 0)
	btnClose.Position = UDim2.new(1, -8, 0, 6)
	btnClose.Size = UDim2.fromOffset(92, 44)

	local function mkScroll(name: string): ScrollingFrame
		local s = Instance.new("ScrollingFrame")
		s.Name = name
		s.Position = UDim2.fromOffset(10, 56)
		s.Size = UDim2.new(1, -20, 1, -64)
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.CanvasSize = UDim2.new()
		s.AutomaticCanvasSize = Enum.AutomaticSize.Y
		s.ScrollingDirection = Enum.ScrollingDirection.Y
		s.ScrollBarThickness = 6
		s.Parent = modal
		local ll = Instance.new("UIListLayout")
		ll.Padding = UDim.new(0, 6)
		ll.SortOrder = Enum.SortOrder.LayoutOrder
		ll.Parent = s
		return s
	end

	local shopList = mkScroll("ShopList")
	local helpList = mkScroll("HelpList")

	local helpText = mkLabel(helpList, "Body", COL.muted, Enum.Font.Gotham, 15)
	helpText.TextScaled = false
	helpText.TextSize = 15
	helpText.TextWrapped = true
	helpText.TextXAlignment = Enum.TextXAlignment.Left
	helpText.TextYAlignment = Enum.TextYAlignment.Top
	helpText.AutomaticSize = Enum.AutomaticSize.Y
	helpText.Size = UDim2.new(1, -8, 0, 0)

	-- Cửa hàng: từng mục có LayoutOrder cố định
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local hdrDaily = mkHeader(shopList, nextOrder())
	local dailyRow = mkRow(shopList, nextOrder(), COL.blue)
	dailyRow.button.Activated:Connect(function()
		Effects.playClick()
		remotes.shopAction:FireServer("daily", "")
	end)

	local hdrQuests = mkHeader(shopList, nextOrder())
	local questRows: { [string]: Row } = {}
	for _, q in ipairs(GameConfig.DAILY_QUESTS) do
		local r = mkRow(shopList, nextOrder(), COL.purple)
		local qid = q.id
		r.button.Activated:Connect(function()
			Effects.playClick()
			remotes.shopAction:FireServer("quest", qid)
		end)
		questRows[q.id] = r
	end

	local hdrUpg = mkHeader(shopList, nextOrder())
	local upgRows: { [string]: Row } = {}
	for _, u in ipairs(GameConfig.F2P_UPGRADES) do
		local r = mkRow(shopList, nextOrder(), COL.amber)
		local uid = u.id
		r.button.Activated:Connect(function()
			Effects.playClick()
			remotes.shopAction:FireServer("upgrade", uid)
		end)
		upgRows[u.id] = r
	end

	local hdrSkins = mkHeader(shopList, nextOrder())
	local skinRows: { [string]: Row } = {}
	for _, s in ipairs(GameConfig.SKINS) do
		local r = mkRow(shopList, nextOrder(), COL.teal)
		local sid = s.id
		r.button.Activated:Connect(function()
			Effects.playClick()
			remotes.shopAction:FireServer("skin", sid)
		end)
		local sw = Instance.new("Frame")
		sw.Name = "Swatch"
		sw.AnchorPoint = Vector2.new(0, 0.5)
		sw.Position = UDim2.new(0, 8, 0.5, 0)
		sw.Size = UDim2.fromOffset(18, 18)
		sw.BackgroundColor3 = Color3.fromRGB(s.color[1], s.color[2], s.color[3])
		sw.Parent = r.frame
		corner(sw, 9)
		r.label.Position = UDim2.new(0, 32, 0, 4)
		r.label.Size = UDim2.new(0.62, -34, 1, -8)
		skinRows[s.id] = r
	end

	local hdrStore = mkHeader(shopList, nextOrder())
	local passRows: { [string]: Row } = {}
	for _, key in ipairs(MonetizationConfig.PASS_ORDER) do
		local r = mkRow(shopList, nextOrder(), COL.amber)
		r.button.Activated:Connect(function()
			Effects.playClick()
			remotes.monetizeRequest:FireServer("gamepass", key)
		end)
		passRows[key] = r
	end
	local prodRows: { [string]: Row } = {}
	for _, key in ipairs(MonetizationConfig.PRODUCT_ORDER) do
		local r = mkRow(shopList, nextOrder(), COL.blue)
		r.button.Activated:Connect(function()
			Effects.playClick()
			remotes.monetizeRequest:FireServer("product", key)
		end)
		prodRows[key] = r
	end

	local hdrBadges = mkHeader(shopList, nextOrder())
	local achLabels: { [string]: TextLabel } = {}
	for _, a in ipairs(GameConfig.ACHIEVEMENTS) do
		local f = rowFrame(shopList, nextOrder(), 34)
		local l = mkLabel(f, "Label", COL.muted, Enum.Font.GothamMedium, 14)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Position = UDim2.fromOffset(10, 3)
		l.Size = UDim2.new(1, -20, 1, -6)
		achLabels[a.id] = l
	end

	local codeFrame = rowFrame(shopList, nextOrder(), 52)
	codeFrame.BackgroundTransparency = 1
	local codeBox = Instance.new("TextBox")
	codeBox.Name = "CodeBox"
	codeBox.Position = UDim2.fromOffset(0, 4)
	codeBox.Size = UDim2.new(0.6, -6, 0, 44)
	codeBox.BackgroundColor3 = COL.panel2
	codeBox.TextColor3 = COL.white
	codeBox.PlaceholderColor3 = COL.muted
	codeBox.ClearTextOnFocus = false
	codeBox.Text = ""
	codeBox.Font = Enum.Font.Gotham
	codeBox.TextSize = 15
	codeBox.Parent = codeFrame
	corner(codeBox, 10)
	local btnRedeem = mkBtn(codeFrame, "Redeem", COL.green, 14)
	btnRedeem.Position = UDim2.new(0.6, 0, 0, 4)
	btnRedeem.Size = UDim2.new(0.4, 0, 0, 44)
	btnRedeem.Activated:Connect(function()
		local code = string.sub(codeBox.Text, 1, 32)
		if #code > 0 then
			Effects.playClick()
			remotes.shopAction:FireServer("code", code)
			codeBox.Text = ""
		end
	end)

	local mode: "none" | "shop" | "help" = "none"
	local lastState: StatePayload? = nil
	local narrowNow = false
	local inTitle = true
	local profileLoaded = false
	local titleAngle = 0.4
	local titleOpenedAt = os.clock()
	local refreshState: (StatePayload) -> () = function(_st: StatePayload) end

	-- ===== Title / Loading Overlay (Safe Toy-Box Lobby) =====
	local titleOverlay = Instance.new("Frame")
	titleOverlay.Name = "TitleOverlay"
	titleOverlay.Size = UDim2.fromScale(1, 1)
	titleOverlay.BackgroundColor3 = COL.panel
	titleOverlay.BackgroundTransparency = 0.30
	titleOverlay.BorderSizePixel = 0
	titleOverlay.ZIndex = 60
	titleOverlay.Parent = gui

	local titleCard = Instance.new("Frame")
	titleCard.Name = "TitleCard"
	titleCard.AnchorPoint = Vector2.new(0.5, 0.5)
	titleCard.Position = UDim2.fromScale(0.5, 0.5)
	titleCard.Size = UDim2.new(0.9, 0, 0, 260)
	titleCard.BackgroundColor3 = COL.panel
	titleCard.BackgroundTransparency = 0.08
	titleCard.ZIndex = 61
	titleCard.Parent = titleOverlay
	corner(titleCard, 16)
	stroke(titleCard, COL.gold, 2.5)
	local tcMax = Instance.new("UISizeConstraint")
	tcMax.MaxSize = Vector2.new(430, 272)
	tcMax.Parent = titleCard

	local lblTitleName = mkLabel(titleCard, "TitleName", COL.gold, Enum.Font.FredokaOne, 28)
	lblTitleName.Position = UDim2.new(0, 14, 0, 20)
	lblTitleName.Size = UDim2.new(1, -28, 0, 44)
	lblTitleName.ZIndex = 62

	local lblTitleSub = mkLabel(titleCard, "TitleSub", COL.muted, Enum.Font.GothamMedium, 15)
	lblTitleSub.Position = UDim2.new(0, 18, 0, 72)
	lblTitleSub.Size = UDim2.new(1, -36, 0, 46)
	lblTitleSub.TextWrapped = true
	lblTitleSub.ZIndex = 62

	local lblTitleStatus = mkLabel(titleCard, "TitleStatus", COL.teal, Enum.Font.GothamBold, 14)
	lblTitleStatus.Position = UDim2.new(0, 18, 0, 124)
	lblTitleStatus.Size = UDim2.new(1, -36, 0, 24)
	lblTitleStatus.ZIndex = 62

	local btnPlay = mkBtn(titleCard, "PlayBtn", COL.green, 18)
	btnPlay.Position = UDim2.new(0.19, 0, 0, 156)
	btnPlay.Size = UDim2.new(0.62, 0, 0, 46)
	btnPlay.ZIndex = 62

	local btnTitleLang = mkBtn(titleCard, "TitleLangBtn", COL.slate, 14)
	btnTitleLang.Position = UDim2.new(0.28, 0, 0, 210)
	btnTitleLang.Size = UDim2.new(0.44, 0, 0, 38)
	btnTitleLang.ZIndex = 62

	local function refreshTitleTexts()
		local ready = profileLoaded or (os.clock() - titleOpenedAt >= 5)
		lblTitleName.Text = T("hud_title_name")
		lblTitleSub.Text = T("hud_title_sub")
		lblTitleStatus.Text = T(if ready then "hud_ready" else "hud_loading")
		lblTitleStatus.TextColor3 = if ready then COL.gold else COL.muted
		btnPlay.Text = T("btn_play")
		btnPlay.BackgroundColor3 = if ready then COL.green else COL.gray
		btnPlay.BackgroundTransparency = if ready then 0 else 0.4
		btnTitleLang.Text = "EN / VI · " .. string.upper(lang)
	end

	local function setHudVisible(vis: boolean)
		top.Visible = vis
		noiseBg.Visible = vis
		catLbl.Visible = vis
		banner.Visible = vis
		for _, a in ipairs(actions) do
			a.btn.Visible = vis
		end
		if not vis then
			toast.Visible = false
			modal.Visible = false
		end
	end
	setHudVisible(false)
	refreshTitleTexts()

	local function refreshStatic()
		btnLang.Text = string.upper(lang)
		btnSfx.Text = if Effects.isSfxEnabled() then T("btn_sfx_on") else T("btn_sfx_off")
		btnHelp.Text = "?"
		btnShop.Text = T("btn_shop")
		for _, a in ipairs(actions) do
			a.btn.Text = T(a.key)
		end
		btnClose.Text = T("btn_close")
		modalTitle.Text = if mode == "help" then T("help_title") else T("btn_shop")
		helpText.Text = T("help_body")
		hdrDaily.Text = T("btn_daily")
		hdrQuests.Text = T("sec_quests")
		hdrUpg.Text = T("sec_upgrades")
		hdrSkins.Text = T("sec_skins")
		hdrStore.Text = T("sec_store")
		hdrBadges.Text = T("sec_badges")
		codeBox.PlaceholderText = T("code_placeholder")
		btnRedeem.Text = T("btn_redeem")
		noiseLbl.Text = T("hud_noise")
		for key, r in pairs(passRows) do
			local spec = MonetizationConfig.GAMEPASSES[key]
			r.label.Text = T("tag_pass") .. ": " .. nameOf(lang, spec.nameEn, spec.nameVi)
			r.button.Text = tostring(spec.priceRobux) .. " R$"
		end
		for key, r in pairs(prodRows) do
			local spec = MonetizationConfig.DEV_PRODUCTS[key]
			r.label.Text = nameOf(lang, spec.nameEn, spec.nameVi)
			r.button.Text = tostring(spec.priceRobux) .. " R$"
		end
	end

	local function setEnabled(b: TextButton, on: boolean, color: Color3)
		b.BackgroundColor3 = if on then color else COL.gray
		b.AutoButtonColor = on
	end

	local function refreshShop(st: StatePayload)
		local pd = st.playerData
		dailyRow.label.Text = F("daily_streak", { pd.streak })
		dailyRow.button.Text = if pd.dailyReady then T("btn_claim") else T("btn_daily_done")
		setEnabled(dailyRow.button, pd.dailyReady, COL.blue)

		for _, q in ipairs(pd.quests) do
			local r = questRows[q.id]
			if r then
				local spec = nil :: GameConfig.QuestSpec?
				for _, qs in ipairs(GameConfig.DAILY_QUESTS) do
					if qs.id == q.id then
						spec = qs
					end
				end
				local nm = if spec then nameOf(lang, spec.nameEn, spec.nameVi) else q.id
				r.label.Text = nm .. "  " .. tostring(math.min(q.progress, q.goal)) .. "/" .. tostring(q.goal) .. " · +" .. tostring(q.reward) .. " " .. T("tag_coins")
				local done = q.progress >= q.goal
				r.button.Text = if q.claimed then T("tag_done") elseif done then T("btn_claim") else T("tag_locked")
				setEnabled(r.button, done and not q.claimed, COL.purple)
			end
		end

		for _, u in ipairs(GameConfig.F2P_UPGRADES) do
			local r = upgRows[u.id]
			local lvl = pd.upgrades[u.id] or 0
			r.label.Text = nameOf(lang, u.nameEn, u.nameVi) .. "  Lv." .. tostring(lvl) .. "/" .. tostring(u.maxLevel)
			if lvl >= u.maxLevel then
				r.button.Text = T("tag_max")
				setEnabled(r.button, false, COL.amber)
			else
				local cost = u.baseCost + lvl * u.stepCost
				r.button.Text = tostring(cost) .. " " .. T("tag_coins")
				setEnabled(r.button, pd.coins >= cost, COL.amber)
			end
		end

		for _, s in ipairs(GameConfig.SKINS) do
			local r = skinRows[s.id]
			r.label.Text = nameOf(lang, s.nameEn, s.nameVi)
			local equipped = (s.kind == "rope" and pd.equippedRope == s.id) or (s.kind == "backpack" and pd.equippedBackpack == s.id)
			if equipped then
				r.button.Text = T("btn_equipped")
				setEnabled(r.button, false, COL.teal)
			elseif pd.ownedSkins[s.id] then
				r.button.Text = T("btn_equip")
				setEnabled(r.button, true, COL.teal)
			else
				r.button.Text = tostring(s.cost) .. " " .. T("tag_coins")
				setEnabled(r.button, pd.coins >= s.cost or s.passKey ~= nil, COL.teal)
			end
		end

		for _, a in ipairs(GameConfig.ACHIEVEMENTS) do
			local l = achLabels[a.id]
			local got = pd.achievements[a.id] == true
			l.Text = (if got then "★ " else "☆ ") .. nameOf(lang, a.nameEn, a.nameVi) .. "  ·  " .. (if got then T("tag_done") else T("tag_locked"))
			l.TextColor3 = if got then COL.gold else COL.muted
		end
	end

	-- ===== Bố cục theo kích thước màn hình =====
	local function relayout()
		local size = gui.AbsoluteSize
		if size.X < 10 or size.Y < 10 then
			return
		end
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local inset = GuiService:GetGuiInset()
		local L = HudLayout.compute(size.X, size.Y, touch, inset.Y)
		local wasNarrow = narrowNow
		narrowNow = L.narrow
		place(top, L.topBar)
		place(lblStatus, L.statusRect)
		place(lblCoins, L.coinsRect)
		for i, b in ipairs(topBtns) do
			place(b, L.topButtons[i])
		end
		place(noiseBg, L.noiseRect)
		place(catLbl, L.catRect)
		place(banner, L.banner)
		place(toast, L.toast)
		for i, a in ipairs(actions) do
			place(a.btn, L.actions[i])
		end
		place(modal, L.modal)
		setHudVisible(not inTitle)
		local st = lastState
		if st and wasNarrow ~= narrowNow then
			refreshState(st)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	UserInputService.LastInputTypeChanged:Connect(relayout)

	local function openMode(m: "shop" | "help")
		if mode == m then
			mode = "none"
		else
			mode = m
		end
		modal.Visible = mode ~= "none"
		shopList.Visible = mode == "shop"
		helpList.Visible = mode == "help"
		refreshStatic()
		local st = lastState
		if st and mode == "shop" then
			refreshShop(st)
		end
	end

	btnShop.Activated:Connect(function()
		Effects.playClick()
		openMode("shop")
	end)
	btnHelp.Activated:Connect(function()
		Effects.playClick()
		openMode("help")
	end)
	btnClose.Activated:Connect(function()
		mode = "none"
		modal.Visible = false
	end)
	btnSfx.Activated:Connect(function()
		Effects.setSfxEnabled(not Effects.isSfxEnabled())
		Effects.playClick()
		refreshStatic()
	end)

	-- ===== Cập nhật theo StateSync =====
	local cdGrapple = 0
	local cdBand = 0
	local maxGrappleCd = GameConfig.GRAPPLE_COOLDOWN
	local maxBandCd = GameConfig.BAND_COOLDOWN
	local cdClock = os.clock()
	local wpAccum = 0

	refreshState = function(st: StatePayload)
		local pd = st.playerData
		if pd.loaded then
			profileLoaded = true
		end
		local hasNotif = pd.dailyReady
		if not hasNotif then
			for _, q in ipairs(pd.quests) do
				if q.progress >= q.goal and not q.claimed then
					hasNotif = true
					break
				end
			end
		end
		shopDot.Visible = hasNotif
		if inTitle then
			refreshTitleTexts()
		end
		local roomNm = T("hud_room_" .. st.room)
		local cleanerSpec = GameConfig.ROOMS[st.room]
		local cleanerNm = nameOf(lang, cleanerSpec.cleanerEn, cleanerSpec.cleanerVi)
		local cleanerTxt = if st.vacuumActive
			then F("hud_cleaner_on", { cleanerNm, st.phaseTimer })
			else F("hud_cleaner_in", { cleanerNm, st.phaseTimer })
		if narrowNow then
			-- màn hẹp: bỏ tên phòng/tên máy cho chữ đủ to, đỏ khi máy đang bật
			lblStatus.Text = F("hud_parts", { st.collectedCount, st.totalParts }) .. " · " .. tostring(st.phaseTimer) .. "s"
			lblCoins.Text = tostring(pd.coins) .. " " .. T("tag_coins") .. " · " .. tostring(pd.hp) .. " HP"
		else
			lblStatus.Text = roomNm .. " · " .. F("hud_parts", { st.collectedCount, st.totalParts }) .. " · " .. cleanerTxt
			lblCoins.Text = F("hud_coins_hp", { pd.coins, pd.hp })
		end
		lblStatus.TextColor3 = if st.vacuumActive then COL.red else COL.ink
		banner.Text = if lang == "vi" then st.bannerVi else st.bannerEn

		local ratio = math.clamp(pd.noise / 1.5, 0, 1)
		noiseFill.Size = UDim2.fromScale(ratio, 1)
		noiseFill.BackgroundColor3 = if ratio > 0.66 then COL.red elseif ratio > 0.33 then COL.amber else COL.green

		local catTxt: string
		if st.catState == "DISTRACTED" then
			catTxt = F("cat_DISTRACTED", { math.ceil(st.catDistractedSec) })
		elseif st.catState == "STALK" and st.catTargetUserId == plr.UserId then
			catTxt = T("cat_STALK_you")
		else
			catTxt = T("cat_" .. st.catState)
		end
		if st.stoveHot then
			catTxt ..= " · " .. T("stove_hot")
		end
		catLbl.Text = catTxt
		local danger = st.catState == "STALK" or st.catState == "POUNCE"
		catLbl.BackgroundColor3 = if danger then COL.red else COL.panel

		cdGrapple = pd.grappleCooldown
		cdBand = pd.bandCooldown
		maxGrappleCd = math.max(cdGrapple, Progression.grappleCooldown(GameConfig.GRAPPLE_COOLDOWN, GameConfig.GRAPPLE_MIN_COOLDOWN, pd.upgrades.long_clip or 0))
		maxBandCd = math.max(cdBand, Progression.bandCooldown(GameConfig.BAND_COOLDOWN, GameConfig.BAND_MIN_COOLDOWN, pd.upgrades.power_band or 0))
		cdClock = os.clock()
		WaypointController.update(st, lang, inTitle)
		if mode == "shop" then
			refreshShop(st)
		end
	end

	local function exitTitle()
		if not inTitle then
			return
		end
		inTitle = false
		titleOverlay.Visible = false
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			local ch = plr.Character
			local hum = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				cam.CameraSubject = hum
			end
		end
		setHudVisible(true)
		relayout()
		remotes.enterGame:FireServer()
		if lastState then
			WaypointController.update(lastState, lang, false)
		end
	end

	btnPlay.Activated:Connect(function()
		local ready = profileLoaded or (os.clock() - titleOpenedAt >= 5)
		if not ready then
			return
		end
		Effects.playClick()
		exitTitle()
	end)

	local function toggleLang()
		lang = if lang == "en" then "vi" else "en"
		Effects.playClick()
		refreshStatic()
		refreshTitleTexts()
		local st = lastState
		if st then
			refreshState(st)
			refreshShop(st)
		end
		remotes.setLanguage:FireServer(lang)
	end
	btnLang.Activated:Connect(toggleLang)
	btnTitleLang.Activated:Connect(toggleLang)

	RunService.Heartbeat:Connect(function(dt: number)
		if inTitle then
			refreshTitleTexts()
			local cam = Workspace.CurrentCamera
			if cam then
				local center = if lastState and lastState.room == "KITCHEN" then Vector3.new(300, 22, -6) else Vector3.new(0, 18, -6)
				titleAngle += dt * 0.16
				local camPos = center + Vector3.new(math.cos(titleAngle) * 36, 28, math.sin(titleAngle) * 36)
				cam.CameraType = Enum.CameraType.Scriptable
				cam.CFrame = CFrame.lookAt(camPos, center)
			end
		end
		local el = os.clock() - cdClock
		local g = math.max(0, cdGrapple - el)
		local b = math.max(0, cdBand - el)
		actions[1].cd.Visible = g > 0.05
		actions[1].cdFill.Visible = g > 0.05
		actions[1].cdFill.Size = UDim2.new(1, 0, math.clamp(g / math.max(0.1, maxGrappleCd), 0, 1), 0)
		actions[1].cd.Text = string.format("%.1f", g)
		actions[2].cd.Visible = b > 0.05
		actions[2].cdFill.Visible = b > 0.05
		actions[2].cdFill.Size = UDim2.new(1, 0, math.clamp(b / math.max(0.1, maxBandCd), 0, 1), 0)
		actions[2].cd.Text = string.format("%.1f", b)
		wpAccum += dt
		if wpAccum >= 0.25 then
			wpAccum = 0
			local st = lastState
			if st then
				WaypointController.update(st, lang, inTitle)
			end
		end
	end)

	remotes.stateSync.OnClientEvent:Connect(function(payload: unknown)
		if type(payload) ~= "table" then
			return
		end
		local st = payload :: StatePayload
		lastState = st
		refreshState(st)
	end)

	remotes.toastNotify.OnClientEvent:Connect(function(msg: unknown)
		if type(msg) == "string" then
			showToast(msg :: string, COL.green)
		end
	end)

	remotes.fxCue.OnClientEvent:Connect(function(raw: unknown)
		if type(raw) ~= "table" then
			return
		end
		local cue = raw :: FxCue
		local text = if lang == "vi" then cue.textVi else cue.textEn
		if cue.kind == "shake" then
			Effects.shake(cue.strength, 0.45)
		elseif cue.kind == "flash" then
			Effects.flash(Color3.new(1, 1, 1), cue.strength)
		elseif cue.kind == "pounce_warn" then
			if cue.x ~= nil and cue.z ~= nil then
				WaypointController.showPounceRing(
					Vector3.new(cue.x :: number, cue.y or 0.4, cue.z :: number),
					cue.radius or GameConfig.CAT_POUNCE_RADIUS,
					GameConfig.CAT_POUNCE_TIME,
					lang
				)
			end
			if text ~= "" then
				Effects.flash(COL.red, 0.35)
				Effects.shake(0.25, 0.3)
				Effects.playTone(0.6, 0.4)
				showToast(text, COL.red)
			end
		elseif cue.kind == "room" then
			Effects.flash(Color3.new(1, 1, 1), 0.6)
			Effects.playJingle({ 1.0, 1.25, 1.5, 2.0 })
			if text ~= "" then
				showBigTitle(text)
			end
		elseif cue.kind == "achievement" then
			Effects.playJingle({ 1.5, 1.9 })
			if text ~= "" then
				showToast(text, COL.amber)
			end
		end
	end)

	-- Phím tắt PC + tay cầm (A = nhảy mặc định nên dùng X / Y / R1)
	UserInputService.InputBegan:Connect(function(inp: InputObject, gp: boolean)
		if gp then
			return
		end
		local k = inp.KeyCode
		if k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonX then
			fireGrapple()
		elseif k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonY then
			fireBand()
		elseif k == Enum.KeyCode.R or k == Enum.KeyCode.ButtonR1 then
			fireGrab()
		elseif k == Enum.KeyCode.ButtonSelect then
			openMode("shop")
		end
	end)

	refreshStatic()
	relayout()
	shopList.Visible = false
	helpList.Visible = false
end

return HudController
