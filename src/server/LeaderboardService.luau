--!strict
-- src/server/LeaderboardService.luau
-- Bảng Xếp Hạng Toàn Cầu (OrderedDataStore, tách Studio/Live, pcall + retry) đặt tại góc an toàn trên tường Nam gần SpawnPad_BEDROOM.
-- Ghi nhận Top Số Lần Thoát Hiểm & Kỷ Lục Thời Gian Thoát Hiểm (ms).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progression = require(Shared:WaitForChild("Progression"))

export type BoardRow = {
	userId: number,
	name: string,
	value: number,
}

local LeaderboardService = {}

local IS_STUDIO = RunService:IsStudio()
local STORE_PREFIX = if IS_STUDIO then "MicroWorldToyRoom_STUDIO_" else "MicroWorldToyRoom_LIVE_"
local ESCAPES_STORE_NAME = STORE_PREFIX .. "LB_Escapes_v1"
local FASTEST_STORE_NAME = STORE_PREFIX .. "LB_BestTime_v1"

local TOP_COUNT = 10
local REFRESH_INTERVAL_SEC = 60
local MIN_WRITE_INTERVAL_SEC = 6
local MAX_NAME_CACHE = 80
local MIN_VALID_TIME_SEC = 5
local MAX_VALID_TIME_SEC = 3600

-- Tọa độ an toàn trên mặt trong WallSouth (z = 59), cách SpawnPad_BEDROOM (0, 1.1, 32) ~26 stud, không chắn bất kỳ khối hay móc nào
local BOARD_POS = Vector3.new(6, 9.5, 58.2)
local BOARD_SIZE = Vector3.new(22, 13, 0.8)

local escapesStore: OrderedDataStore? = nil
local fastestStore: OrderedDataStore? = nil
local initialized = false

local lastWriteAt: { [number]: number } = {}
local nameCache: { [number]: string } = {}
local nameCacheOrder: { number } = {}

local fallbackEscapes: { BoardRow } = {}
local fallbackFastest: { BoardRow } = {}

local escapeLabels: { TextLabel } = {}
local fastestLabels: { TextLabel } = {}
local statusLabel: TextLabel? = nil

local function resolveName(userId: number): string
	if userId <= 0 then
		return "Guest"
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.Name
		return online.Name
	end
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local ok, result = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local finalName = if ok and type(result) == "string" and #result > 0 then result else ("Player_" .. tostring(userId))
	if nameCache[userId] == nil then
		table.insert(nameCacheOrder, userId)
		while #nameCacheOrder > MAX_NAME_CACHE do
			local oldest = table.remove(nameCacheOrder, 1)
			if oldest ~= nil then
				nameCache[oldest] = nil
			end
		end
	end
	nameCache[userId] = finalName
	return finalName
end

local function parseUserId(key: string): number
	local digits = string.match(key, "(%d+)$")
	return tonumber(digits) or 0
end

local function upsertFallback(list: { BoardRow }, userId: number, displayName: string, value: number, ascending: boolean)
	local found = false
	for _, row in ipairs(list) do
		if row.userId == userId then
			found = true
			row.name = displayName
			if ascending then
				if value < row.value then
					row.value = value
				end
			else
				if value > row.value then
					row.value = value
				end
			end
			break
		end
	end
	if not found then
		table.insert(list, { userId = userId, name = displayName, value = value })
	end
	table.sort(list, function(a: BoardRow, b: BoardRow): boolean
		if ascending then
			return a.value < b.value
		end
		return a.value > b.value
	end)
	while #list > TOP_COUNT do
		table.remove(list)
	end
end

local function mkColumnPanel(parent: Frame, name: string, pos: UDim2, titleText: string, accent: Color3): { TextLabel }
	local col = Instance.new("Frame")
	col.Name = name
	col.Position = pos
	col.Size = UDim2.new(0.475, 0, 1, -110)
	col.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	col.BorderSizePixel = 0
	col.Parent = parent

	local colCorner = Instance.new("UICorner")
	colCorner.CornerRadius = UDim.new(0, 12)
	colCorner.Parent = col
	local colStroke = Instance.new("UIStroke")
	colStroke.Color = accent
	colStroke.Thickness = 2
	colStroke.Parent = col

	local hdr = Instance.new("TextLabel")
	hdr.Name = "Header"
	hdr.Position = UDim2.new(0, 12, 0, 8)
	hdr.Size = UDim2.new(1, -24, 0, 40)
	hdr.BackgroundTransparency = 1
	hdr.TextColor3 = accent
	hdr.Font = Enum.Font.GothamBold
	hdr.TextScaled = true
	hdr.Text = titleText
	hdr.Parent = col

	local labels: { TextLabel } = {}
	for i = 1, TOP_COUNT do
		local row = Instance.new("TextLabel")
		row.Name = "Row_" .. tostring(i)
		row.Position = UDim2.new(0, 14, 0, 52 + (i - 1) * 42)
		row.Size = UDim2.new(1, -28, 0, 38)
		row.BackgroundColor3 = if i % 2 == 1 then Color3.fromRGB(15, 23, 42) else Color3.fromRGB(23, 33, 50)
		row.BackgroundTransparency = 0.25
		row.BorderSizePixel = 0
		row.TextColor3 = if i == 1 then Color3.fromRGB(250, 204, 21) elseif i == 2 then Color3.fromRGB(226, 232, 240) elseif i == 3 then Color3.fromRGB(251, 146, 60) else Color3.fromRGB(203, 213, 225)
		row.Font = if i <= 3 then Enum.Font.GothamBold else Enum.Font.GothamMedium
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextSize = 24
		row.Text = string.format("  #%d   ---", i)
		row.Parent = col

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 6)
		rc.Parent = row
		table.insert(labels, row)
	end
	return labels
end

local function buildBoard3D(parentFolder: Folder)
	local existing = parentFolder:FindFirstChild("GlobalLeaderboardBoard")
	if existing then
		existing:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = "GlobalLeaderboardBoard"

	local framePart = Instance.new("Part")
	framePart.Name = "BoardFrame"
	framePart.Size = BOARD_SIZE + Vector3.new(1.2, 1.2, 0.2)
	framePart.CFrame = CFrame.new(BOARD_POS + Vector3.new(0, 0, 0.15))
	framePart.Color = Color3.fromRGB(140, 88, 46)
	framePart.Material = Enum.Material.Wood
	framePart.Anchored = true
	framePart.CanCollide = false
	framePart.CanTouch = false
	framePart.CanQuery = false
	framePart.Parent = model

	local trimPart = Instance.new("Part")
	trimPart.Name = "BoardTrim"
	trimPart.Size = Vector3.new(BOARD_SIZE.X + 0.6, 0.45, 0.6)
	trimPart.CFrame = CFrame.new(BOARD_POS + Vector3.new(0, BOARD_SIZE.Y / 2 + 0.4, -0.1))
	trimPart.Color = Color3.fromRGB(250, 204, 21)
	trimPart.Material = Enum.Material.Neon
	trimPart.Anchored = true
	trimPart.CanCollide = false
	trimPart.CanTouch = false
	trimPart.CanQuery = false
	trimPart.Parent = model

	local screenPart = Instance.new("Part")
	screenPart.Name = "BoardScreen"
	screenPart.Size = BOARD_SIZE
	screenPart.CFrame = CFrame.new(BOARD_POS)
	screenPart.Color = Color3.fromRGB(15, 23, 42)
	screenPart.Material = Enum.Material.SmoothPlastic
	screenPart.Anchored = true
	screenPart.CanCollide = false
	screenPart.CanTouch = false
	screenPart.CanQuery = false
	screenPart.Parent = model
	model.PrimaryPart = screenPart

	local sGui = Instance.new("SurfaceGui")
	sGui.Name = "LeaderboardSurface"
	sGui.Face = Enum.NormalId.Front
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sGui.CanvasSize = Vector2.new(1100, 650)
	sGui.LightInfluence = 0.15
	sGui.MaxDistance = 120
	sGui.Parent = screenPart

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	root.BorderSizePixel = 0
	root.Parent = sGui

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.new(0, 18, 0, 10)
	title.Size = UDim2.new(1, -36, 0, 52)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(250, 204, 21)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = "GLOBAL LEADERBOARD · BẢNG XẾP HẠNG TOÀN CẦU"
	title.Parent = root

	local sub = Instance.new("TextLabel")
	sub.Name = "Status"
	sub.Position = UDim2.new(0, 18, 0, 62)
	sub.Size = UDim2.new(1, -36, 0, 26)
	sub.BackgroundTransparency = 1
	sub.TextColor3 = Color3.fromRGB(148, 163, 184)
	sub.Font = Enum.Font.GothamMedium
	sub.TextScaled = true
	sub.Text = if IS_STUDIO then "STUDIO MODE · CHẾ ĐỘ THỬ NGHIỆM" else "LIVE TOP 10 · CẬP NHẬT MỖI 60s"
	sub.Parent = root
	statusLabel = sub

	escapeLabels = mkColumnPanel(root, "EscapesCol", UDim2.new(0.018, 0, 0, 96), "TOP ESCAPES · SỐ LẦN THOÁT", Color3.fromRGB(56, 189, 248))
	fastestLabels = mkColumnPanel(root, "FastestCol", UDim2.new(0.507, 0, 0, 96), "BEST TIME · KỶ LỤC THỜI GIAN", Color3.fromRGB(52, 211, 153))

	model.Parent = parentFolder
end

local function renderColumn(labels: { TextLabel }, rows: { BoardRow }, isTime: boolean)
	for i = 1, TOP_COUNT do
		local lbl = labels[i]
		if not lbl or lbl.Parent == nil then
			continue
		end
		local row = rows[i]
		if row then
			local shortName = if #row.name > 16 then (string.sub(row.name, 1, 15) .. "…") else row.name
			local valTxt = if isTime then Progression.formatEscapeTime(row.value / 1000) else (tostring(row.value) .. "x")
			lbl.Text = string.format("  #%d  %-16s  %s", i, shortName, valTxt)
		else
			lbl.Text = string.format("  #%d  ---", i)
		end
	end
end

local function fetchOrdered(ods: OrderedDataStore?, ascending: boolean, minValue: number?): { BoardRow }?
	if not ods then
		return nil
	end
	for attempt = 1, 3 do
		local ok, pagesOrErr = pcall(function(): DataStorePages
			return ods:GetSortedAsync(ascending, TOP_COUNT, minValue)
		end)
		if ok and pagesOrErr then
			local rawPage: { unknown } = pagesOrErr:GetCurrentPage()
			local rows: { BoardRow } = {}
			for _, rawItem in ipairs(rawPage) do
				if type(rawItem) == "table" then
					local item = rawItem :: { key: unknown, value: unknown }
					if type(item.key) == "string" and type(item.value) == "number" then
						local uid = parseUserId(item.key)
						local val = math.floor(item.value)
						if uid > 0 and val > 0 then
							table.insert(rows, {
								userId = uid,
								name = resolveName(uid),
								value = val,
							})
						end
					end
				end
			end
			return rows
		end
		if attempt < 3 then
			task.wait(0.5 * attempt)
		end
	end
	return nil
end

function LeaderboardService.refreshBoard()
	local escRows = fetchOrdered(escapesStore, false, 1)
	local fastRows = fetchOrdered(fastestStore, true, MIN_VALID_TIME_SEC * 1000)
	if escRows and #escRows > 0 then
		renderColumn(escapeLabels, escRows, false)
	else
		renderColumn(escapeLabels, fallbackEscapes, false)
	end
	if fastRows and #fastRows > 0 then
		renderColumn(fastestLabels, fastRows, true)
	else
		renderColumn(fastestLabels, fallbackFastest, true)
	end
	local sub = statusLabel
	if sub and sub.Parent ~= nil then
		if escapesStore == nil then
			sub.Text = "SESSION BOARD · BẢNG TẠM TRONG PHIÊN"
		elseif IS_STUDIO then
			sub.Text = "STUDIO LEADERBOARD · TOP 10"
		else
			sub.Text = "GLOBAL TOP 10 · LIVE"
		end
	end
end

local function updateOrderedWithRetry(ods: OrderedDataStore, key: string, transform: (number?) -> number)
	for attempt = 1, 3 do
		local ok = pcall(function()
			ods:UpdateAsync(key, function(oldVal: number?, _keyInfo: DataStoreKeyInfo): (number, { number }?, {}?)
				return transform(oldVal), nil, nil
			end)
		end)
		if ok then
			return
		end
		if attempt < 3 then
			task.wait(0.5 * attempt)
		end
	end
end

function LeaderboardService.recordEscape(plr: Player, totalEscapes: number, durationSec: number)
	local uid = plr.UserId
	local cleanEscapes = math.max(1, math.floor(totalEscapes))
	local validTime = durationSec >= MIN_VALID_TIME_SEC and durationSec <= MAX_VALID_TIME_SEC
	local timeMs = if validTime then math.floor(durationSec * 1000 + 0.5) else 0

	upsertFallback(fallbackEscapes, uid, plr.Name, cleanEscapes, false)
	if validTime and timeMs > 0 then
		upsertFallback(fallbackFastest, uid, plr.Name, timeMs, true)
	end
	renderColumn(escapeLabels, fallbackEscapes, false)
	renderColumn(fastestLabels, fallbackFastest, true)

	if uid <= 0 then
		return
	end
	local now = os.clock()
	local prevWrite = lastWriteAt[uid]
	if prevWrite and (now - prevWrite) < MIN_WRITE_INTERVAL_SEC then
		return
	end
	lastWriteAt[uid] = now

	local key = "u_" .. tostring(uid)
	local escDs = escapesStore
	local fastDs = fastestStore
	task.spawn(function()
		if escDs then
			updateOrderedWithRetry(escDs, key, function(oldVal: number?): number
				return math.max(if oldVal ~= nil then oldVal else 0, cleanEscapes)
			end)
		end
		if fastDs and validTime and timeMs > 0 then
			updateOrderedWithRetry(fastDs, key, function(oldVal: number?): number
				if oldVal ~= nil and oldVal > 0 and oldVal <= timeMs then
					return oldVal
				end
				return timeMs
			end)
		end
	end)
end

function LeaderboardService.init(mapFolder: Folder)
	if initialized then
		return
	end
	initialized = true
	buildBoard3D(mapFolder)

	local okEsc, dsEsc = pcall(function(): OrderedDataStore
		return DataStoreService:GetOrderedDataStore(ESCAPES_STORE_NAME)
	end)
	if okEsc then
		escapesStore = dsEsc
	end
	local okFast, dsFast = pcall(function(): OrderedDataStore
		return DataStoreService:GetOrderedDataStore(FASTEST_STORE_NAME)
	end)
	if okFast then
		fastestStore = dsFast
	end

	task.spawn(function()
		LeaderboardService.refreshBoard()
		while true do
			task.wait(REFRESH_INTERVAL_SEC)
			LeaderboardService.refreshBoard()
		end
	end)
end

function LeaderboardService.cleanupPlayer(userId: number)
	lastWriteAt[userId] = nil
end

return LeaderboardService
