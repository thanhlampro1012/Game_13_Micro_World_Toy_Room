--!strict
-- src/client/WaypointController.luau
-- Điểm đánh dấu 3D cho 4 linh kiện, Máy Phóng To và vòng cảnh báo Mèo Boss vồ

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))

type StatePayload = GameTypes.StatePayload
type Lang = Localization.Lang

local WaypointController = {}

local cachedMap: Folder? = nil
local partLabels: { [string]: TextLabel } = {}
local enlargerLabels: { [string]: TextLabel } = {}

local function makeBeacon(part: BasePart, name: string, offsetY: number, width: number, col: Color3): TextLabel
	local old = part:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.new(0, width, 0, 28)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 240
	bb.Enabled = false
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	lbl.BackgroundTransparency = 0.2
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = lbl
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = 1.5
	s.Parent = lbl
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = 8
	tc.MaxTextSize = 13
	tc.Parent = lbl
	return lbl
end

local function ensureAttached(folder: Folder)
	if cachedMap ~= folder then
		cachedMap = folder
		partLabels = {}
		enlargerLabels = {}
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BasePart") then
				if string.sub(d.Name, 1, 5) == "Part_" then
					local pid = string.sub(d.Name, 6)
					partLabels[pid] = makeBeacon(d, "WpPart", 3.6, 136, d.Color)
				elseif d.Name == "EnlargerMachine" or d.Name == "EnlargerMachine_K" then
					enlargerLabels[d.Name] = makeBeacon(d, "WpEnlarger", 5.8, 160, Color3.fromRGB(56, 189, 248))
				end
			end
		end
	end
end

local function setBeaconState(lbl: TextLabel?, visible: boolean, text: string?, color: Color3?)
	if not lbl or lbl.Parent == nil then
		return
	end
	local bb = lbl.Parent
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = visible
	end
	if visible and text then
		lbl.Text = text
	end
	if color then
		lbl.TextColor3 = color
		local st = lbl:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = color
		end
	end
end

local function getMyPos(): Vector3?
	local char = Players.LocalPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function withDist(lbl: TextLabel?, text: string, myPos: Vector3?): string
	if not (lbl and myPos) then
		return text
	end
	local bb = lbl.Parent
	local part = if bb then bb.Parent else nil
	if part and part:IsA("BasePart") then
		local dist = math.floor((part.Position - myPos).Magnitude + 0.5)
		return text .. " · " .. tostring(dist) .. "m"
	end
	return text
end

function WaypointController.update(st: StatePayload, lang: Lang, hidden: boolean)
	local folder = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if not (folder and folder:IsA("Folder")) then
		return
	end
	ensureAttached(folder)

	if hidden then
		for _, lbl in pairs(partLabels) do
			setBeaconState(lbl, false, nil, nil)
		end
		for _, lbl in pairs(enlargerLabels) do
			setBeaconState(lbl, false, nil, nil)
		end
		return
	end

	local myPos = getMyPos()
	local visibleParts: { [string]: boolean } = {}
	for _, p in ipairs(st.parts) do
		if not p.collected then
			visibleParts[p.id] = true
			local lbl = partLabels[p.id]
			if lbl then
				local pName = if lang == "vi" then p.nameVi else p.nameEn
				local col = if lbl.Parent and lbl.Parent.Parent and lbl.Parent.Parent:IsA("BasePart")
					then (lbl.Parent.Parent :: BasePart).Color
					else Color3.fromRGB(250, 204, 21)
				setBeaconState(lbl, true, withDist(lbl, pName, myPos), col)
			end
		end
	end
	for pid, lbl in pairs(partLabels) do
		if not visibleParts[pid] then
			setBeaconState(lbl, false, nil, nil)
		end
	end

	local activeMachine = GameConfig.ROOMS[st.room].machine
	local ready = st.collectedCount >= st.totalParts
	for mName, lbl in pairs(enlargerLabels) do
		if mName == activeMachine then
			local txt = if ready
				then Localization.t(lang, "hud_wp_enlarger_ready")
				else Localization.fmt(lang, "hud_wp_enlarger", { st.collectedCount, st.totalParts })
			local col = if ready then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(56, 189, 248)
			setBeaconState(lbl, true, withDist(lbl, txt, myPos), col)
		else
			setBeaconState(lbl, false, nil, nil)
		end
	end
end

function WaypointController.showPounceRing(pos: Vector3, radius: number, duration: number, lang: Lang)
	local outer = Instance.new("Part")
	outer.Name = "CatPounceOuter"
	outer.Shape = Enum.PartType.Cylinder
	outer.Size = Vector3.new(0.2, radius * 2, radius * 2)
	outer.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	outer.Color = Color3.fromRGB(239, 68, 68)
	outer.Material = Enum.Material.Neon
	outer.Transparency = 0.45
	outer.Anchored = true
	outer.CanCollide = false
	outer.CanQuery = false
	outer.CanTouch = false
	outer.Parent = Workspace

	local lbl = makeBeacon(outer, "WpPounce", 4.0, 148, Color3.fromRGB(248, 113, 113))
	setBeaconState(lbl, true, Localization.t(lang, "hud_wp_pounce"), Color3.fromRGB(248, 113, 113))

	local inner = Instance.new("Part")
	inner.Name = "CatPounceInner"
	inner.Shape = Enum.PartType.Cylinder
	inner.Size = Vector3.new(0.28, 0.5, 0.5)
	inner.CFrame = CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))
	inner.Color = Color3.fromRGB(248, 113, 113)
	inner.Material = Enum.Material.Neon
	inner.Transparency = 0.25
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
	inner.CanTouch = false
	inner.Parent = Workspace

	local dur = math.max(0.15, duration)
	TweenService:Create(inner, TweenInfo.new(dur, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.28, radius * 2, radius * 2),
	}):Play()

	task.delay(dur + 0.25, function()
		if outer.Parent then
			outer:Destroy()
		end
		if inner.Parent then
			inner:Destroy()
		end
	end)
end

return WaypointController
