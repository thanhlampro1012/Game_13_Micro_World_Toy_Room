--!strict
-- src/client/FtueGuideController.luau
-- FTUE trực quan 60 giây đầu (Client-only): Highlight nhẹ lên điểm móc kẹp giấy / linh kiện gần nhất
-- kèm nhắc ngắn 1 dòng song ngữ EN/VI, tự tắt sau lần móc & nhặt đầu tiên (hoặc hết 60s), tôn trọng ReduceMotion.
-- 0 Instance.new trong Heartbeat/RenderStepped.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local HudLayout = require(script.Parent:WaitForChild("HudLayout"))

type StatePayload = GameTypes.StatePayload
type RoomId = GameTypes.RoomId
type Lang = Localization.Lang
type Rect = HudLayout.Rect

type AnchorRef = { part: BasePart, room: RoomId }

local FtueGuideController = {}

local FTUE_DURATION_SEC = 60
local HIGHLIGHT_NAME = "ToyRoomFtueHighlight"

local highlight: Highlight? = nil
local hintLabel: TextLabel? = nil

local cachedMap: Folder? = nil
local anchorRefs: { AnchorRef } = {}
local partById: { [string]: BasePart } = {}

local startedAt = 0.0
local finished = false
local didGrapple = false
local didCollect = false
local lastRoom: RoomId? = nil
local knownCollected: { [string]: boolean } = {}
local scanAccum = 0.0
local pulseTime = 0.0

local function roomOfInstance(inst: Instance): RoomId
	if inst:FindFirstAncestor("Kitchen") then
		return "KITCHEN"
	end
	return "BEDROOM"
end

local function ensureCache()
	local folder = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if not (folder and folder:IsA("Folder")) then
		return
	end
	if cachedMap == folder then
		return
	end
	cachedMap = folder
	anchorRefs = {}
	partById = {}
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 16) == "PaperclipAnchor_" then
				table.insert(anchorRefs, { part = d, room = roomOfInstance(d) })
			elseif string.sub(d.Name, 1, 5) == "Part_" then
				partById[string.sub(d.Name, 6)] = d
			end
		end
	end
end

local function hideVisuals()
	local hl = highlight
	if hl then
		hl.Enabled = false
		hl.Adornee = nil
	end
	local lbl = hintLabel
	if lbl then
		lbl.Visible = false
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

local function nearestAnchor(room: RoomId, myPos: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDist = math.huge
	for _, a in ipairs(anchorRefs) do
		if a.room == room and a.part.Parent ~= nil then
			local d = (a.part.Position - myPos).Magnitude
			if d < bestDist then
				bestDist = d
				best = a.part
			end
		end
	end
	return best
end

local function nearestUncollectedPart(st: StatePayload, myPos: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDist = math.huge
	for _, p in ipairs(st.parts) do
		if not p.collected then
			local partInst = partById[p.id]
			if partInst and partInst.Parent ~= nil then
				local d = (partInst.Position - myPos).Magnitude
				if d < bestDist then
					bestDist = d
					best = partInst
				end
			end
		end
	end
	return best
end

function FtueGuideController.init(gui: ScreenGui)
	local oldHl = Workspace:FindFirstChild(HIGHLIGHT_NAME)
	if oldHl then
		oldHl:Destroy()
	end
	local hl = Instance.new("Highlight")
	hl.Name = HIGHLIGHT_NAME
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = Color3.fromRGB(250, 204, 21)
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 0.65
	hl.OutlineTransparency = 0.12
	hl.Enabled = false
	hl.Parent = Workspace
	highlight = hl

	local lbl = Instance.new("TextLabel")
	lbl.Name = "FtueHint"
	lbl.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	lbl.BackgroundTransparency = 0.12
	lbl.TextColor3 = Color3.fromRGB(254, 240, 138)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Visible = false
	lbl.ZIndex = 4
	lbl.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 204, 21)
	stroke.Thickness = 1.5
	stroke.Parent = lbl
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = 9
	tc.MaxTextSize = 14
	tc.Parent = lbl

	hintLabel = lbl
	ensureCache()
end

function FtueGuideController.layout(r: Rect)
	local lbl = hintLabel
	if not lbl then
		return
	end
	lbl.Position = UDim2.fromOffset(r.x, r.y)
	lbl.Size = UDim2.fromOffset(r.w, r.h)
end

function FtueGuideController.onState(st: StatePayload, lang: Lang, inTitle: boolean)
	if finished then
		return
	end
	if inTitle or st.playerData.inLobby then
		hideVisuals()
		return
	end
	if startedAt == 0 then
		startedAt = os.clock()
		lastRoom = st.room
		knownCollected = {}
		for _, p in ipairs(st.parts) do
			knownCollected[p.id] = p.collected
		end
	elseif lastRoom ~= st.room then
		lastRoom = st.room
		knownCollected = {}
		for _, p in ipairs(st.parts) do
			knownCollected[p.id] = p.collected
		end
	else
		for _, p in ipairs(st.parts) do
			if p.collected and knownCollected[p.id] == false then
				didCollect = true
			end
			knownCollected[p.id] = p.collected
		end
	end

	if st.playerData.grappleCooldown > 0 then
		didGrapple = true
	end

	if (didGrapple and didCollect) or (os.clock() - startedAt >= FTUE_DURATION_SEC) then
		finished = true
		hideVisuals()
		return
	end

	local lbl = hintLabel
	if lbl and lbl.Visible then
		lbl.Text = Localization.t(lang, if not didGrapple then "hud_ftue_hook" else "hud_ftue_part")
	end
end

function FtueGuideController.step(dt: number, st: StatePayload?, lang: Lang, inTitle: boolean, reduceMotion: boolean)
	if finished then
		return
	end
	if inTitle or not st or st.playerData.inLobby then
		hideVisuals()
		return
	end
	if startedAt > 0 and (os.clock() - startedAt >= FTUE_DURATION_SEC) then
		finished = true
		hideVisuals()
		return
	end

	local hl = highlight
	local lbl = hintLabel
	if not hl or not lbl then
		return
	end

	if not reduceMotion and hl.Enabled then
		pulseTime += dt
		hl.FillTransparency = 0.62 + 0.14 * math.sin(pulseTime * 4.2)
		hl.OutlineTransparency = 0.1 + 0.12 * math.abs(math.sin(pulseTime * 2.1))
	else
		hl.FillTransparency = 0.65
		hl.OutlineTransparency = 0.12
	end

	scanAccum += dt
	if scanAccum < 0.25 then
		return
	end
	scanAccum = 0

	ensureCache()
	local myPos = getMyPos()
	if not myPos then
		hideVisuals()
		return
	end

	local target: BasePart? = nil
	local promptKey: string
	if not didGrapple then
		target = nearestAnchor(st.room, myPos)
		promptKey = "hud_ftue_hook"
		hl.FillColor = Color3.fromRGB(250, 204, 21)
	else
		target = nearestUncollectedPart(st, myPos)
		promptKey = "hud_ftue_part"
		hl.FillColor = if target then target.Color else Color3.fromRGB(56, 189, 248)
	end

	if target then
		if hl.Adornee ~= target then
			hl.Adornee = target
		end
		hl.Enabled = true
		lbl.Text = Localization.t(lang, promptKey)
		lbl.Visible = true
	else
		hideVisuals()
	end
end

return FtueGuideController
