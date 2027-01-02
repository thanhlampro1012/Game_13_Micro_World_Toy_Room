--!strict
-- src/server/ToyRoomSurvivalService.luau
-- Gameplay Game 13: móc kẹp giấy có dây Beam 3D (Pha 1.1), phím đàn lò xo (Pha 1.2), Mèo Boss nghe tiếng ồn → rình → vồ (Pha 2.1),
-- lốc bụi Máy Hút Bụi / Robot Lau Nhà (Pha 2.2), Nút Áo Vàng + trượt thước kẻ (Pha 3.1), Nhà Bếp Khổng Lồ (Pha 3.2),
-- skin balo/dây (Pha 4.2), kiểm tra dịch chuyển cho móc/nhặt/lắp (Pha 5.1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))
local Localization = require(Shared:WaitForChild("Localization"))
local Progression = require(Shared:WaitForChild("Progression"))

local AnalyticsManager = require(script.Parent:WaitForChild("AnalyticsManager"))
local CatBrain = require(script.Parent:WaitForChild("CatBrain"))
local DataProfileService = require(script.Parent:WaitForChild("DataProfileService"))
local GrappleMath = require(script.Parent:WaitForChild("GrappleMath"))
local LeaderboardService = require(script.Parent:WaitForChild("LeaderboardService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local MovementValidator = require(script.Parent:WaitForChild("MovementValidator"))

type RoomId = GameTypes.RoomId
type SurvivalPhase = GameTypes.SurvivalPhase
type PartItemState = GameTypes.PartItemState
type StatePayload = GameTypes.StatePayload
type FxCue = GameTypes.FxCue
type Lang = Localization.Lang

export type RemotesBundle = {
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
	fxCue: RemoteEvent,
}

type Zone = { cf: CFrame, size: Vector3 }

type PState = {
	hp: number,
	grappleCd: number,
	bandCd: number,
	noise: number,
	lang: Lang,
	mv: MovementValidator.State,
	catHitCd: number,
	bounceCd: number,
	pullCd: number,
	suckCd: number,
	stoveMsgCd: number,
	lastVy: number,
	rulerStart: number,
	inLobby: boolean,
}

type KeyInfo = { part: BasePart, base: CFrame, cd: number }
type GoldInfo = { part: BasePart, room: RoomId, taken: boolean }
type AnchorInfo = { part: BasePart, room: RoomId }

local ToyRoomSurvivalService = {}

local mapRef: Folder? = nil
local remotesRef: RemotesBundle? = nil
local byName: { [string]: BasePart } = {}
local anchors: { AnchorInfo } = {}
local keys: { KeyInfo } = {}
local golds: { GoldInfo } = {}
local burners: { { part: BasePart, zone: Zone } } = {}

local room: RoomId = "BEDROOM"
local phase: SurvivalPhase = "SCAVENGE"
local collected: { [string]: boolean } = {}
local vacuumTimer = GameConfig.VACUUM_INTERVAL
local vacuumActive = false
local cleanerAngle = 0.0
local stoveTimer = GameConfig.STOVE_OFF_SEC
local stoveHot = false
local escapeToken = 0
local clockNow = 0.0
local runStartClock = 0.0
local activeRunStarted = false
local syncAccum = 0.0
local acAccum = 0.0
local goldAccum = 0.0
local bannerFn: (Lang) -> string = function(lang: Lang): string
	return Localization.t(lang, "msg_banner_start")
end

local pstate: { [number]: PState } = {}
local activeRopes: { [number]: { Attachment } } = {}
local friendPairs: { [number]: { [number]: boolean } } = {}
local friendCounts: { [number]: number } = {}

local function recountFriends(userId: number): number
	local map = friendPairs[userId]
	if not map then
		friendCounts[userId] = 0
		return 0
	end
	local count = 0
	for _ in pairs(map) do
		count += 1
	end
	friendCounts[userId] = count
	return count
end

local function totalCoinMultiplier(plr: Player): number
	return MonetizationService.coinMultiplier(plr) * Progression.friendCoinMultiplier(friendCounts[plr.UserId] or 0)
end

local function hasActivePlayer(): boolean
	for _, st in pairs(pstate) do
		if not st.inLobby then
			return true
		end
	end
	return false
end

local function clearPlayerRopes(userId: number)
	local list = activeRopes[userId]
	if not list then
		return
	end
	activeRopes[userId] = nil
	for _, att in ipairs(list) do
		if att.Parent ~= nil then
			att:Destroy()
		end
	end
end

local function clearAllRopes()
	for userId, _ in pairs(activeRopes) do
		clearPlayerRopes(userId)
	end
end

-- Mèo Boss
local catModel: Model? = nil
local catBrain: CatBrain.Brain? = nil
local catFeetToPivot = 8.0
local catTail: BasePart? = nil
local catTailOffset = CFrame.new()
local catEyes: { BasePart } = {}
local catAlertShown = false
local cleanerModels: { [RoomId]: Model } = {}

local CAT_PARAMS: CatBrain.Params = {
	hearThreshold = GameConfig.CAT_HEAR_THRESHOLD,
	hearRadius = GameConfig.CAT_HEAR_RADIUS,
	stalkSec = GameConfig.CAT_STALK_SEC,
	stalkSpeed = GameConfig.CAT_STALK_SPEED,
	pounceRange = GameConfig.CAT_POUNCE_RANGE,
	pounceTime = GameConfig.CAT_POUNCE_TIME,
	pounceHeight = GameConfig.CAT_POUNCE_HEIGHT,
	recoverSec = GameConfig.CAT_RECOVER_SEC,
	patrolSpeed = GameConfig.CAT_PATROL_SPEED,
	walkSpeed = 16,
	chaseSpeed = 26,
}

local AC_PARAMS: MovementValidator.Params = {
	maxSpeed = GameConfig.AC_MAX_SPEED,
	fallSpeed = GameConfig.AC_FALL_SPEED,
	tolerance = GameConfig.AC_TOLERANCE,
	lockSec = GameConfig.AC_LOCK_SEC,
	snapbackDist = GameConfig.AC_SNAPBACK_DIST,
}

---------------------------------------------------------------- tiện ích
local function v3(t: { x: number, y: number, z: number }): Vector3
	return Vector3.new(t.x, t.y, t.z)
end

local function tbl(p: Vector3): { x: number, y: number, z: number }
	return { x = p.X, y = p.Y, z = p.Z }
end

local function find(name: string): BasePart?
	return byName[name]
end

-- Vùng gameplay là khối tĩnh → tính một lần rồi nhớ (tránh cấp phát bảng mỗi frame)
local zoneCache: { [string]: Zone } = {}
local function zoneOf(name: string): Zone?
	local z = zoneCache[name]
	if z then
		return z
	end
	local p = byName[name]
	if p then
		local nz: Zone = { cf = p.CFrame, size = p.Size }
		zoneCache[name] = nz
		return nz
	end
	return nil
end

local function inZone(z: Zone, pos: Vector3): boolean
	local lp = z.cf:PointToObjectSpace(pos)
	return math.abs(lp.X) <= z.size.X / 2 and math.abs(lp.Y) <= z.size.Y / 2 and math.abs(lp.Z) <= z.size.Z / 2
end

local function roomOfInstance(inst: Instance): RoomId
	if inst:FindFirstAncestor("Kitchen") then
		return "KITCHEN"
	end
	return "BEDROOM"
end

local function hrpOf(plr: Player): BasePart?
	local char = plr.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function langOf(plr: Player): Lang
	local st = pstate[plr.UserId]
	return if st then st.lang else "en"
end

local function partName(lang: Lang, id: string): string
	for _, spec in ipairs(GameConfig.PARTS) do
		if spec.id == id then
			return if lang == "vi" then spec.nameVi else spec.nameEn
		end
	end
	return id
end

local function roomName(lang: Lang, id: RoomId): string
	local spec = GameConfig.ROOMS[id]
	return if lang == "vi" then spec.nameVi else spec.nameEn
end

function ToyRoomSurvivalService.langOf(plr: Player): Lang
	return langOf(plr)
end

function ToyRoomSurvivalService.notify(plr: Player, key: string, args: { string | number })
	local r = remotesRef
	if r then
		r.toastNotify:FireClient(plr, Localization.fmt(langOf(plr), key, args))
	end
end

-- Toast cho kết quả hành động: chèn tên (EN/VI) làm tham số {1}
function ToyRoomSurvivalService.notifyResult(plr: Player, key: string, args: { string | number }, nameEn: string?, nameVi: string?)
	local lang = langOf(plr)
	local full: { string | number } = {}
	if nameEn then
		local nm: string | number = if lang == "vi" then (nameVi or nameEn) else nameEn
		table.insert(full, nm)
	end
	for _, a in ipairs(args) do
		table.insert(full, a)
	end
	ToyRoomSurvivalService.notify(plr, key, full)
end

local function notifyAllWith(build: (lang: Lang) -> string)
	local r = remotesRef
	if not r then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		r.toastNotify:FireClient(plr, build(langOf(plr)))
	end
end

local function fxText(plr: Player, kind: GameTypes.FxKind, strength: number, textEn: string, textVi: string, x: number?, y: number?, z: number?, radius: number?)
	local r = remotesRef
	if not r then
		return
	end
	local cue: FxCue = { kind = kind, strength = strength, textEn = textEn, textVi = textVi, x = x, y = y, z = z, radius = radius }
	r.fxCue:FireClient(plr, cue)
end

local function fx(plr: Player, kind: GameTypes.FxKind, strength: number)
	fxText(plr, kind, strength, "", "")
end

local function setBanner(key: string, args: { string | number })
	bannerFn = function(lang: Lang): string
		return Localization.fmt(lang, key, args)
	end
end

local function roomEnterText(lang: Lang, r: RoomId): string
	return Localization.fmt(lang, "msg_room_enter", { roomName(lang, r) })
end

local function roomParts(): { GameConfig.PartSpec }
	local out: { GameConfig.PartSpec } = {}
	for _, spec in ipairs(GameConfig.PARTS) do
		if spec.room == room then
			table.insert(out, spec)
		end
	end
	return out
end

local function collectedCount(): number
	local n = 0
	for _, spec in ipairs(roomParts()) do
		if collected[spec.id] then
			n += 1
		end
	end
	return n
end

local function goldLeft(): number
	local n = 0
	for _, g in ipairs(golds) do
		if g.room == room and not g.taken then
			n += 1
		end
	end
	return n
end

local function announceAchievements(plr: Player, ids: { string })
	for _, id in ipairs(ids) do
		for _, a in ipairs(GameConfig.ACHIEVEMENTS) do
			if a.id == id then
				fxText(plr, "achievement", 1, Localization.fmt("en", "msg_achievement", { a.nameEn }), Localization.fmt("vi", "msg_achievement", { a.nameVi }))
			end
		end
	end
end

local function bump(plr: Player, stat: string, n: number)
	announceAchievements(plr, DataProfileService.bumpStat(plr, stat, n))
end

---------------------------------------------------------------- đồng bộ trạng thái
local function syncPlayer(plr: Player)
	local r = remotesRef
	local st = pstate[plr.UserId]
	if not r or not st then
		return
	end
	local prof = DataProfileService.get(plr)
	local parts: { PartItemState } = {}
	for _, spec in ipairs(roomParts()) do
		table.insert(parts, { id = spec.id, nameEn = spec.nameEn, nameVi = spec.nameVi, collected = collected[spec.id] == true })
	end
	local brain = catBrain
	local payload: StatePayload = {
		room = room,
		phase = phase,
		phaseTimer = math.max(0, math.ceil(vacuumTimer)),
		collectedCount = collectedCount(),
		totalParts = #parts,
		vacuumActive = vacuumActive,
		stoveHot = stoveHot and room == "KITCHEN",
		catState = if brain then brain.state else "PATROL",
		catTargetUserId = if brain then brain.targetId else 0,
		catDistractedSec = if brain then math.ceil(brain.distractSec) else 0,
		catPounceActive = brain ~= nil and brain.state == "POUNCE",
		catPounceX = if brain then brain.target.x else 0,
		catPounceY = if brain then brain.target.y else 0,
		catPounceZ = if brain then brain.target.z else 0,
		goldButtonsLeft = goldLeft(),
		parts = parts,
		playerData = {
			coins = prof.coins,
			escapes = prof.stats.escapes or 0,
			hp = math.floor(st.hp),
			noise = math.floor(st.noise * 100) / 100,
			grappleCooldown = math.max(0, math.ceil(st.grappleCd * 10) / 10),
			bandCooldown = math.max(0, math.ceil(st.bandCd * 10) / 10),
			upgrades = prof.upgrades,
			quests = DataProfileService.quests(plr),
			ownedSkins = prof.ownedSkins,
			equippedRope = prof.equippedRope,
			equippedBackpack = prof.equippedBackpack,
			achievements = prof.achievements,
			dailyReady = DataProfileService.dailyReady(plr),
			streak = prof.streak,
			loaded = DataProfileService.isLoaded(plr),
			inLobby = st.inLobby,
			friendBonusPct = Progression.friendBonusPct(friendCounts[plr.UserId] or 0),
			graphicsQuality = prof.graphicsQuality,
		},
		bannerEn = bannerFn("en"),
		bannerVi = bannerFn("vi"),
	}
	r.stateSync:FireClient(plr, payload)
end

local function syncAll()
	for _, plr in ipairs(Players:GetPlayers()) do
		syncPlayer(plr)
	end
end

---------------------------------------------------------------- di chuyển do server
local function teleportPlayer(plr: Player, pos: Vector3)
	clearPlayerRopes(plr.UserId)
	local char = plr.Character
	local st = pstate[plr.UserId]
	if not char or not st then
		return
	end
	char:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)))
	MovementValidator.reset(st.mv, pos.X, pos.Y + 3, pos.Z, clockNow)
end

local function spawnPos(r: RoomId): Vector3
	local pad = find(GameConfig.ROOMS[r].spawnPad)
	return if pad then pad.Position else Vector3.new(0, 2, 32)
end

local function push(plr: Player, hrp: BasePart, vel: Vector3)
	local st = pstate[plr.UserId]
	if st then
		MovementValidator.allow(st.mv, clockNow, GameConfig.AC_IMPULSE_SEC, math.max(GameConfig.AC_IMPULSE_SPEED, vel.Magnitude + 30))
	end
	hrp:ApplyImpulse(vel * hrp.AssemblyMass)
end

local function damage(plr: Player, amount: number, key: string)
	local st = pstate[plr.UserId]
	if not st then
		return
	end
	st.hp -= amount
	fx(plr, "flash", math.clamp(amount / 25, 0.3, 1))
	if st.hp <= 0 then
		st.hp = GameConfig.STARTING_HP
		teleportPlayer(plr, spawnPos(room))
		notifyAllWith(function(lang: Lang): string
			return Localization.fmt(lang, "msg_respawn", { plr.DisplayName })
		end)
	elseif key ~= "" then
		notifyAllWith(function(lang: Lang): string
			return Localization.fmt(lang, key, { plr.DisplayName, amount })
		end)
	end
end

---------------------------------------------------------------- tiếng ồn → mèo
local function makeNoise(plr: Player, pos: Vector3, loud: number, soft: boolean)
	local st = pstate[plr.UserId]
	if not st or st.inLobby then
		return
	end
	local l = loud
	if soft then
		l *= Progression.noiseMultiplier(DataProfileService.get(plr).upgrades.soft_steps or 0)
	end
	st.noise = math.min(1.5, st.noise + l)
	local brain = catBrain
	if brain and CatBrain.hear(brain, { x = pos.X, y = pos.Y, z = pos.Z, loudness = l, sourceId = plr.UserId }) then
		ToyRoomSurvivalService.notify(plr, "msg_cat_heard", {})
		local body = if catModel then catModel:FindFirstChild("CatBossBody") else nil
		local meow = if body then body:FindFirstChild("Meow") else nil
		if meow and meow:IsA("Sound") then
			meow:Play()
		end
	end
end

---------------------------------------------------------------- vòng chơi & phòng
local function resetRun()
	clearAllRopes()
	collected = {}
	phase = "SCAVENGE"
	runStartClock = clockNow
	activeRunStarted = hasActivePlayer()
	vacuumTimer = GameConfig.VACUUM_INTERVAL
	vacuumActive = false
	cleanerAngle = 0.0
	stoveTimer = GameConfig.STOVE_OFF_SEC
	stoveHot = false
	for _, spec in ipairs(GameConfig.PARTS) do
		local p = find("Part_" .. spec.id)
		if p then
			p.Transparency = 0
		end
	end
	for _, g in ipairs(golds) do
		g.taken = false
		g.part.Transparency = 0
	end
	for _, b in ipairs(burners) do
		b.part.Color = Color3.fromRGB(127, 29, 29)
		local l = b.part:FindFirstChildOfClass("PointLight")
		if l then
			l.Enabled = false
		end
	end
	bannerFn = function(lang: Lang): string
		return roomEnterText(lang, room)
	end
end

local function catZoneFor(r: RoomId): CatBrain.Zone
	local z = zoneOf(GameConfig.ROOMS[r].catZone)
	local floorPart = if r == "KITCHEN" then find("KitchenTile_2_3") else find("BedroomRug")
	local floorY = if floorPart then floorPart.Position.Y + floorPart.Size.Y / 2 else 0
	if z then
		return { cx = z.cf.Position.X, cz = z.cf.Position.Z, hx = z.size.X / 2, hz = z.size.Z / 2, floorY = floorY }
	end
	return { cx = 0, cz = 20, hx = 20, hz = 20, floorY = floorY }
end

local function switchRoom(nextRoom: RoomId)
	room = nextRoom
	resetRun()
	local brain = catBrain
	if brain then
		CatBrain.setZone(brain, catZoneFor(room))
	end
	local pad = spawnPos(room)
	for i, plr in ipairs(Players:GetPlayers()) do
		local st = pstate[plr.UserId]
		if st and st.inLobby then
			continue
		end
		local char = plr.Character
		if char then
			pcall(function()
				char:ScaleTo(GameConfig.CHAR_SCALE)
			end)
		end
		teleportPlayer(plr, pad + Vector3.new((i - 1) % 2 * 4 - 2, 0, math.floor((i - 1) / 2) * 4))
		fxText(plr, "room", 1, roomEnterText("en", room), roomEnterText("vi", room))
	end
	syncAll()
end

local function nextRoomOf(r: RoomId): RoomId
	local order = GameConfig.ROOM_ORDER
	local idx = table.find(order, r) or 1
	return order[(idx % #order) + 1]
end

local function doEscape()
	phase = "ESCAPED"
	clearAllRopes()
	escapeToken += 1
	local token = escapeToken
	local machine = find(GameConfig.ROOMS[room].machine)
	if machine then
		local burst = machine:FindFirstChild("EnlargeBurst")
		if burst and burst:IsA("ParticleEmitter") then
			burst:Emit(120)
		end
	end
	local wasKitchen = room == "KITCHEN"
	local escapeDuration = math.max(0, clockNow - runStartClock)
	local escapeSku = "escape_" .. string.lower(room)
	for _, plr in ipairs(Players:GetPlayers()) do
		local st = pstate[plr.UserId]
		if st and st.inLobby then
			continue
		end
		local char = plr.Character
		if char then
			pcall(function()
				char:ScaleTo(1.0)
			end)
		end
		DataProfileService.addCoins(plr, GameConfig.ESCAPE_REWARD, totalCoinMultiplier(plr), Enum.AnalyticsEconomyTransactionType.Gameplay.Name, escapeSku)
		bump(plr, "escapes", 1)
		if wasKitchen then
			bump(plr, "kitchenEscapes", 1)
		end
		local totalEscapes = DataProfileService.get(plr).stats.escapes or 1
		LeaderboardService.recordEscape(plr, totalEscapes, escapeDuration)
		AnalyticsManager.logOnboardingStep(plr, "EscapedToKitchen")
		fx(plr, "shake", 0.6)
	end
	setBanner("msg_escaped", { GameConfig.ESCAPE_REWARD })
	notifyAllWith(function(lang: Lang): string
		return Localization.fmt(lang, "msg_escaped", { GameConfig.ESCAPE_REWARD })
	end)
	local nextRoom = nextRoomOf(room)
	task.delay(1.2, function()
		if token == escapeToken then
			notifyAllWith(function(lang: Lang): string
				return Localization.fmt(lang, "msg_next_room", { roomName(lang, nextRoom) })
			end)
		end
	end)
	task.delay(GameConfig.ROOM_SWITCH_DELAY, function()
		if token == escapeToken then
			switchRoom(nextRoom)
		end
	end)
	syncAll()
end

---------------------------------------------------------------- skin
function ToyRoomSurvivalService.applyBackpack(plr: Player)
	local char = plr.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("ToyBackpack")
	if old then
		old:Destroy()
	end
	local prof = DataProfileService.get(plr)
	if prof.equippedBackpack == "no_backpack" then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local bp = Instance.new("Part")
	bp.Name = "ToyBackpack"
	bp.Shape = Enum.PartType.Cylinder
	bp.Size = Vector3.new(0.35, 1.5, 1.5)
	bp.Color = DataProfileService.skinColor(prof.equippedBackpack)
	bp.Material = if prof.equippedBackpack == "thimble_backpack" then Enum.Material.Metal else Enum.Material.Plastic
	bp.CanCollide = false
	bp.CanQuery = false
	bp.CanTouch = false
	bp.Massless = true
	bp.CFrame = torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2 + 0.2) * CFrame.Angles(0, math.rad(90), 0)
	for i = 1, 4 do
		local hole = Instance.new("Part")
		hole.Name = "Hole" .. tostring(i)
		hole.Shape = Enum.PartType.Cylinder
		hole.Size = Vector3.new(0.38, 0.22, 0.22)
		hole.Color = Color3.fromRGB(30, 41, 59)
		hole.CanCollide = false
		hole.CanQuery = false
		hole.CanTouch = false
		hole.Massless = true
		local ox = if i % 2 == 0 then 0.22 else -0.22
		local oy = if i <= 2 then 0.22 else -0.22
		hole.CFrame = bp.CFrame * CFrame.new(0, oy, ox)
		local w = Instance.new("WeldConstraint")
		w.Part0 = bp
		w.Part1 = hole
		w.Parent = hole
		hole.Parent = bp
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = bp
	weld.Parent = bp
	bp.Parent = char
end

local function ropeColor(plr: Player): ColorSequence
	local prof = DataProfileService.get(plr)
	if prof.equippedRope == "rainbow_clip" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 114, 182)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(250, 204, 21)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(56, 189, 248)),
		})
	end
	local rope = prof.equippedRope
	if MonetizationService.hasGamepass(plr, "golden_clip") and rope == "silver_clip" then
		rope = "golden_clip"
	end
	return ColorSequence.new(DataProfileService.skinColor(rope))
end

---------------------------------------------------------------- vòng đời người chơi
function ToyRoomSurvivalService.init(mapFolder: Folder, remotes: RemotesBundle)
	mapRef = mapFolder
	remotesRef = remotes
	for _, d in ipairs(mapFolder:GetDescendants()) do
		if d:IsA("BasePart") then
			byName[d.Name] = d
			if string.sub(d.Name, 1, 16) == "PaperclipAnchor_" then
				table.insert(anchors, { part = d, room = roomOfInstance(d) })
			elseif string.sub(d.Name, 1, 4) == "Key_" then
				table.insert(keys, { part = d, base = d.CFrame, cd = 0 })
			elseif string.sub(d.Name, 1, 11) == "GoldButton_" then
				table.insert(golds, { part = d, room = roomOfInstance(d), taken = false })
			end
		end
	end
	for i = 1, 4 do
		local b = find("StoveBurner_" .. tostring(i))
		local z = zoneOf("Zone_Stove_" .. tostring(i))
		if b and z then
			table.insert(burners, { part = b, zone = z })
		end
	end
	for _, rid in ipairs(GameConfig.ROOM_ORDER) do
		local m = mapFolder:FindFirstChild(GameConfig.ROOMS[rid].cleanerModel)
		if m and m:IsA("Model") then
			cleanerModels[rid] = m
		end
	end
	local cm = mapFolder:FindFirstChild("CatBoss")
	if cm and cm:IsA("Model") and cm.PrimaryPart then
		catModel = cm
		local primary = cm.PrimaryPart :: BasePart
		local minBottom = math.huge
		for _, d in ipairs(cm:GetDescendants()) do
			if d:IsA("BasePart") then
				minBottom = math.min(minBottom, d.Position.Y - d.Size.Y / 2)
			end
		end
		catFeetToPivot = primary.Position.Y - minBottom
		local tail = cm:FindFirstChild("CatBossTail")
		if tail and tail:IsA("BasePart") then
			catTail = tail
			catTailOffset = primary.CFrame:ToObjectSpace(tail.CFrame)
		end
		for _, eye in ipairs({ "CatBossEyeL", "CatBossEyeR" }) do
			local e = cm:FindFirstChild(eye)
			if e and e:IsA("BasePart") then
				table.insert(catEyes, e)
			end
		end
		catBrain = CatBrain.new(catZoneFor("BEDROOM"), CAT_PARAMS)
	end
	resetRun()
	setBanner("msg_banner_start", {})
end

function ToyRoomSurvivalService.onCharacterAdded(plr: Player)
	clearPlayerRopes(plr.UserId)
	local st = pstate[plr.UserId]
	if st then
		st.hp = GameConfig.STARTING_HP
		st.mv.ready = false
		st.lastVy = 0
		st.rulerStart = 0
	end
	local char = plr.Character
	if not char then
		return
	end
	pcall(function()
		char:ScaleTo(GameConfig.CHAR_SCALE)
	end)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = GameConfig.WALK_SPEED
		hum.UseJumpPower = false
		hum.JumpHeight = GameConfig.JUMP_HEIGHT
	end
	ToyRoomSurvivalService.applyBackpack(plr)
	if st and st.inLobby then
		teleportPlayer(plr, Vector3.new(-46, 11.7, 6))
	elseif room ~= "BEDROOM" then
		teleportPlayer(plr, spawnPos(room))
	end
end

function ToyRoomSurvivalService.handleEnterGame(plr: Player)
	local st = pstate[plr.UserId]
	if not st or not st.inLobby then
		return
	end
	st.inLobby = false
	st.hp = GameConfig.STARTING_HP
	if not activeRunStarted and collectedCount() == 0 then
		runStartClock = clockNow
		activeRunStarted = true
	end
	local idx = table.find(Players:GetPlayers(), plr) or 1
	local offset = Vector3.new((idx - 1) % 2 * 4 - 2, 0, math.floor((idx - 1) / 2) * 4)
	teleportPlayer(plr, spawnPos(room) + offset)
	syncPlayer(plr)
end

local function refreshFriendsForJoin(plr: Player)
	local uid = plr.UserId
	friendPairs[uid] = {}
	friendCounts[uid] = 0
	if uid <= 0 then
		return
	end
	task.spawn(function()
		for _, other in ipairs(Players:GetPlayers()) do
			if plr.Parent == nil or friendPairs[uid] == nil then
				return
			end
			local otherId = other.UserId
			if other ~= plr and otherId > 0 and friendPairs[otherId] ~= nil then
				local ok, isFriend = pcall(function(): boolean
					return plr:IsFriendsWithAsync(otherId)
				end)
				if ok and isFriend == true and plr.Parent ~= nil and other.Parent ~= nil then
					local myMap = friendPairs[uid]
					local otherMap = friendPairs[otherId]
					if myMap and otherMap then
						local prevMyPct = Progression.friendBonusPct(friendCounts[uid] or 0)
						local prevOtherPct = Progression.friendBonusPct(friendCounts[otherId] or 0)
						myMap[otherId] = true
						otherMap[uid] = true
						local newMyPct = Progression.friendBonusPct(recountFriends(uid))
						local newOtherPct = Progression.friendBonusPct(recountFriends(otherId))
						if newMyPct > prevMyPct then
							ToyRoomSurvivalService.notify(plr, "msg_friend_bonus", { newMyPct })
						end
						if newOtherPct > prevOtherPct then
							ToyRoomSurvivalService.notify(other, "msg_friend_bonus", { newOtherPct })
						end
						syncPlayer(plr)
						syncPlayer(other)
					end
				end
			end
		end
	end)
end

function ToyRoomSurvivalService.onPlayerAdded(plr: Player)
	pstate[plr.UserId] = {
		hp = GameConfig.STARTING_HP,
		grappleCd = 0,
		bandCd = 0,
		noise = 0,
		lang = Localization.detectLang(plr.LocaleId),
		mv = MovementValidator.new(),
		catHitCd = 0,
		bounceCd = 0,
		pullCd = 0,
		suckCd = 0,
		stoveMsgCd = 0,
		lastVy = 0,
		rulerStart = 0,
		inLobby = true,
	}
	AnalyticsManager.logOnboardingStep(plr, "JoinedToyRoom")
	refreshFriendsForJoin(plr)
	if plr.Character then
		ToyRoomSurvivalService.onCharacterAdded(plr)
	end
	if DataProfileService.hasStore() and not DataProfileService.isPersistent(plr) then
		ToyRoomSurvivalService.notify(plr, "msg_save_off", {})
	end
	syncPlayer(plr)
end

function ToyRoomSurvivalService.onPlayerRemoving(userId: number)
	clearPlayerRopes(userId)
	pstate[userId] = nil
	friendPairs[userId] = nil
	friendCounts[userId] = nil
	for otherId, map in pairs(friendPairs) do
		if map[userId] then
			map[userId] = nil
			recountFriends(otherId)
			local other = Players:GetPlayerByUserId(otherId)
			if other then
				syncPlayer(other)
			end
		end
	end
	local brain = catBrain
	if brain and brain.targetId == userId and brain.state == "STALK" then
		brain.state = "RECOVER"
		brain.timer = 0
	end
end

function ToyRoomSurvivalService.setLanguage(plr: Player, lang: Lang)
	local st = pstate[plr.UserId]
	if st then
		st.lang = lang
	end
	syncPlayer(plr)
end

function ToyRoomSurvivalService.setGraphicsQuality(plr: Player, level: number)
	DataProfileService.setGraphicsQuality(plr, level)
	syncPlayer(plr)
end

function ToyRoomSurvivalService.refresh(plr: Player)
	syncPlayer(plr)
end

---------------------------------------------------------------- hành động người chơi
local function validatedPos(plr: Player, hrp: BasePart): Vector3?
	local st = pstate[plr.UserId]
	if not st then
		return nil
	end
	if not MovementValidator.canInteract(st.mv, clockNow) then
		ToyRoomSurvivalService.notify(plr, "msg_cheat", {})
		return nil
	end
	if not st.mv.ready then
		return hrp.Position
	end
	-- dùng vị trí server đã xác thực, không tin vị trí vừa nhảy cóc
	local safe = Vector3.new(st.mv.x, st.mv.y, st.mv.z)
	if (safe - hrp.Position).Magnitude > 12 then
		return safe
	end
	return hrp.Position
end

function ToyRoomSurvivalService.handleGrapple(plr: Player)
	local st = pstate[plr.UserId]
	local hrp = hrpOf(plr)
	if not st or not hrp or st.inLobby or phase == "ESCAPED" or st.grappleCd > 0 then
		return
	end
	local pos = validatedPos(plr, hrp)
	if not pos then
		return
	end
	local lvl = DataProfileService.get(plr).upgrades.long_clip or 0
	local range = Progression.grappleRange(GameConfig.GRAPPLE_BASE_RANGE, GameConfig.GRAPPLE_RANGE_PER_LEVEL, lvl)
	local list: { CatBrain.Vec3 } = {}
	local parts: { BasePart } = {}
	for _, a in ipairs(anchors) do
		if a.room == room then
			table.insert(list, tbl(a.part.Position))
			table.insert(parts, a.part)
		end
	end
	local idx = GrappleMath.chooseAnchor(tbl(pos), list, range)
	if not idx then
		return
	end
	local anchor = parts[idx]
	st.grappleCd = Progression.grappleCooldown(GameConfig.GRAPPLE_COOLDOWN, GameConfig.GRAPPLE_MIN_COOLDOWN, lvl)
	local vel = GrappleMath.launchVelocity(tbl(hrp.Position), tbl(anchor.Position), Workspace.Gravity, 3.5)
	local want = v3(vel)
	push(plr, hrp, want - hrp.AssemblyLinearVelocity)
	-- Dây Beam 3D từ tay tới móc, căng dần
	local char = plr.Character
	local hand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) else nil
	local holder: BasePart = if hand and hand:IsA("BasePart") then hand else hrp
	local a1 = anchor:FindFirstChild("HookAttachment")
	if a1 and a1:IsA("Attachment") then
		clearPlayerRopes(plr.UserId)
		local a0 = Instance.new("Attachment")
		a0.Name = "RopeAttachment"
		a0.Parent = holder
		local beam = Instance.new("Beam")
		beam.Name = "PaperclipRope"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ropeColor(plr)
		beam.Width0 = 0.22
		beam.Width1 = 0.14
		beam.Segments = 14
		beam.FaceCamera = true
		beam.LightEmission = 0.35
		beam.CurveSize0 = 4
		beam.CurveSize1 = -2
		beam.Parent = a0
		local userId = plr.UserId
		activeRopes[userId] = { a0 }
		TweenService:Create(beam, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CurveSize0 = 0, CurveSize1 = 0 }):Play()
		task.delay(GameConfig.GRAPPLE_ROPE_SEC, function()
			local cur = activeRopes[userId]
			if cur then
				local foundIdx = table.find(cur, a0)
				if foundIdx then
					table.remove(cur, foundIdx)
					if #cur == 0 then
						activeRopes[userId] = nil
					end
				end
			end
			if a0.Parent ~= nil then
				a0:Destroy()
			end
		end)
	end
	makeNoise(plr, hrp.Position, GameConfig.NOISE_GRAPPLE, false)
	AnalyticsManager.logOnboardingStep(plr, "FirstGrappleHook")
	syncPlayer(plr)
end

function ToyRoomSurvivalService.canDistractCat(plr: Player): boolean
	local st = pstate[plr.UserId]
	return st ~= nil and not st.inLobby and phase ~= "ESCAPED" and catBrain ~= nil
end

function ToyRoomSurvivalService.distractCat(extraSec: number, point: Vector3?): boolean
	local brain = catBrain
	if not brain or phase == "ESCAPED" then
		return false
	end
	local z = brain.zone
	local target = point or Vector3.new(z.cx + (math.random() - 0.5) * z.hx, z.floorY, z.cz + (math.random() - 0.5) * z.hz)
	local secs = GameConfig.CAT_DISTRACT_SEC + extraSec
	CatBrain.distract(brain, tbl(target), secs)
	notifyAllWith(function(lang: Lang): string
		return Localization.fmt(lang, "msg_cat_distracted", { math.ceil(secs) })
	end)
	syncAll()
	return true
end

function ToyRoomSurvivalService.handleFireRubberband(plr: Player)
	local st = pstate[plr.UserId]
	local hrp = hrpOf(plr)
	local brain = catBrain
	-- Chặn bắn dây chun từ khu an toàn Lobby hoặc khi màn đã thoát xong (chống farm thành tựu cat_tamer & phá AI Mèo)
	if not st or st.inLobby or phase == "ESCAPED" or not hrp or not brain or st.bandCd > 0 then
		return
	end
	local prof = DataProfileService.get(plr)
	st.bandCd = Progression.bandCooldown(GameConfig.BAND_COOLDOWN, GameConfig.BAND_MIN_COOLDOWN, prof.upgrades.power_band or 0)
	local look = hrp.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local raw = hrp.Position + flat * GameConfig.BAND_THROW_DIST
	local z = brain.zone
	local target = Vector3.new(math.clamp(raw.X, z.cx - z.hx, z.cx + z.hx), z.floorY + 0.3, math.clamp(raw.Z, z.cz - z.hz, z.cz + z.hz))
	local secs = Progression.distractSeconds(GameConfig.CAT_DISTRACT_SEC, prof.upgrades.cat_bell or 0)
	-- dây chun 3D bay ra rồi nằm trên sàn
	local band = Instance.new("Part")
	band.Name = "Rubberband"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(0.4, 2.6, 2.6)
	band.Color = Color3.fromRGB(249, 115, 22)
	band.Material = Enum.Material.Rubber
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.CFrame = CFrame.new(hrp.Position)
	band.Parent = mapRef
	TweenService:Create(band, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(target) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
	task.delay(secs, function()
		band:Destroy()
	end)
	CatBrain.distract(brain, tbl(target), secs)
	bump(plr, "distractions", 1)
	notifyAllWith(function(lang: Lang): string
		return Localization.fmt(lang, "msg_cat_distracted", { math.ceil(secs) })
	end)
	syncAll()
end

function ToyRoomSurvivalService.handleCollectOrBuild(plr: Player)
	local st = pstate[plr.UserId]
	local hrp = hrpOf(plr)
	if not st or st.inLobby or not hrp or phase == "ESCAPED" then
		return
	end
	local pos = validatedPos(plr, hrp)
	if not pos then
		return
	end
	local mult = totalCoinMultiplier(plr)
	local list = roomParts()
	for _, spec in ipairs(list) do
		local p = find("Part_" .. spec.id)
		if not collected[spec.id] and p and (pos - p.Position).Magnitude <= GameConfig.PART_GRAB_RANGE then
			collected[spec.id] = true
			p.Transparency = 0.88
			DataProfileService.addCoins(plr, GameConfig.PART_REWARD, mult, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "part_" .. spec.id)
			AnalyticsManager.logOnboardingStep(plr, "CollectedFirstPart")
			makeNoise(plr, pos, GameConfig.NOISE_COLLECT, false)
			local count, total = collectedCount(), #list
			setBanner("hud_parts", { count, total })
			notifyAllWith(function(lang: Lang): string
				return Localization.fmt(lang, "msg_part_found", { plr.DisplayName, partName(lang, spec.id), count, total })
			end)
			syncAll()
			return
		end
	end
	local machine = find(GameConfig.ROOMS[room].machine)
	if machine and (pos - machine.Position).Magnitude <= GameConfig.MACHINE_RANGE then
		if collectedCount() >= #list then
			doEscape()
		else
			ToyRoomSurvivalService.notify(plr, "msg_need_parts", { collectedCount(), #list })
		end
	end
end

---------------------------------------------------------------- nhịp server
local function updateCat(dt: number)
	local brain = catBrain
	local model = catModel
	if not brain or not model then
		return
	end
	local track: CatBrain.Vec3? = nil
	if brain.targetId ~= 0 then
		local target = Players:GetPlayerByUserId(brain.targetId)
		local thrp = if target then hrpOf(target) else nil
		if thrp then
			track = tbl(thrp.Position)
		end
	end
	for _, e in ipairs(CatBrain.step(brain, dt, track)) do
		if e.kind == "pounce_start" then
			local landY = brain.zone.floorY + 0.15
			for _, plr in ipairs(Players:GetPlayers()) do
				local st = pstate[plr.UserId]
				if st and not st.inLobby then
					local isTgt = plr.UserId == e.targetId
					fxText(
						plr,
						"pounce_warn",
						1,
						if isTgt then Localization.t("en", "msg_pounce_warn") else "",
						if isTgt then Localization.t("vi", "msg_pounce_warn") else "",
						e.x,
						landY,
						e.z,
						GameConfig.CAT_POUNCE_RADIUS
					)
				end
			end
		elseif e.kind == "pounce_land" then
			local land = Vector3.new(e.x, e.y, e.z)
			for _, plr in ipairs(Players:GetPlayers()) do
				local hrp = hrpOf(plr)
				local st = pstate[plr.UserId]
				if hrp and st and not st.inLobby then
					local d = hrp.Position - land
					local flatD = Vector3.new(d.X, d.Y * 0.5, d.Z).Magnitude
					if flatD <= GameConfig.CAT_POUNCE_RADIUS and st.catHitCd <= 0 then
						st.catHitCd = 1.5
						local away = Vector3.new(d.X, 0, d.Z)
						away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
						push(plr, hrp, away * 48 + Vector3.new(0, 40, 0))
						damage(plr, GameConfig.CAT_POUNCE_DAMAGE, "msg_cat_hit")
					end
					if d.Magnitude < 45 then
						fx(plr, "shake", math.clamp(1 - d.Magnitude / 45, 0.2, 1))
					end
				end
			end
		end
	end
	-- chạm phải mèo khi đang tuần tra/rình
	if brain.state == "PATROL" or brain.state == "STALK" then
		for _, plr in ipairs(Players:GetPlayers()) do
			local hrp = hrpOf(plr)
			local st = pstate[plr.UserId]
			if hrp and st and not st.inLobby and st.catHitCd <= 0 then
				local d = hrp.Position - v3(brain.pos)
				if Vector3.new(d.X, 0, d.Z).Magnitude < GameConfig.CAT_TOUCH_RADIUS and math.abs(d.Y) < 8 then
					st.catHitCd = 1.5
					local away = Vector3.new(d.X, 0, d.Z)
					away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
					push(plr, hrp, away * 36 + Vector3.new(0, 28, 0))
					damage(plr, GameConfig.CAT_TOUCH_DAMAGE, "msg_cat_hit")
				end
			end
		end
	end
	local pose = CatBrain.pose(brain)
	local cf = CFrame.new(pose.x, pose.y + catFeetToPivot - pose.crouch * 2.2, pose.z) * CFrame.Angles(0, pose.yaw, 0) * CFrame.Angles(pose.pitch, 0, 0)
	model:PivotTo(cf)
	local tail = catTail
	if tail then
		tail.CFrame = cf * catTailOffset * CFrame.Angles(0, pose.tail, 0)
	end
	if pose.alert ~= catAlertShown then
		catAlertShown = pose.alert
		for _, e in ipairs(catEyes) do
			e.Color = if pose.alert then Color3.fromRGB(239, 68, 68) else Color3.fromRGB(34, 197, 94)
			local l = e:FindFirstChildOfClass("PointLight")
			if l then
				l.Color = e.Color
			end
		end
	end
end

local function updateCleaner(dt: number)
	local spec = GameConfig.ROOMS[room]
	local model = cleanerModels[room]
	local zone = zoneOf(spec.cleanerZone)
	if not (model and zone) then
		return
	end
	local speed = if vacuumActive then 0.9 else 0.22
	cleanerAngle += dt * speed
	local t = cleanerAngle
	local c = zone.cf.Position
	local floorY = c.Y - zone.size.Y / 2
	local pos = Vector3.new(c.X + math.cos(t) * zone.size.X * 0.45, floorY + 2, c.Z + math.sin(t) * zone.size.Z * 0.45)
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, -t * 1.5, 0))
	local bot = model:FindFirstChild(spec.cleanerModel)
	local ring = model:FindFirstChild(spec.cleanerModel .. "WarningRing")
	if ring and ring:IsA("BasePart") then
		ring.Transparency = if vacuumActive then 0.15 elseif vacuumTimer <= GameConfig.VACUUM_WARN_SEC then 0.4 else 0.75
	end
	if bot and bot:IsA("BasePart") then
		local att = bot:FindFirstChild("VortexAttachment")
		if att then
			local dust = att:FindFirstChild("DustVortex")
			local sparks = att:FindFirstChild("DustSparks")
			if dust and dust:IsA("ParticleEmitter") then
				dust.Rate = if vacuumActive then 70 else 3
			end
			if sparks and sparks:IsA("ParticleEmitter") then
				sparks.Rate = if vacuumActive then 30 else 0
			end
		end
	end
	if not vacuumActive then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = hrpOf(plr)
		local st = pstate[plr.UserId]
		if hrp and st and not st.inLobby and hrp.Position.Y < floorY + 8 then
			local diff = Vector3.new(pos.X - hrp.Position.X, 0, pos.Z - hrp.Position.Z)
			local d = diff.Magnitude
			if d < GameConfig.VACUUM_SUCK_RADIUS and st.suckCd <= 0 then
				st.suckCd = 1.6
				local away = if d > 0.1 then -diff.Unit else Vector3.new(0, 0, 1)
				push(plr, hrp, away * 55 + Vector3.new(0, 45, 0))
				damage(plr, GameConfig.VACUUM_SUCK_DAMAGE, "msg_sucked")
			elseif d < GameConfig.VACUUM_PULL_RADIUS and d > 0.5 and st.pullCd <= 0 then
				-- kéo theo nhịp: nhấc nhẹ khỏi sàn để ma sát không triệt tiêu lực hút
				st.pullCd = 0.25
				local grip = DataProfileService.get(plr).upgrades.grip_boots or 0
				local pull = Progression.vacuumPull(GameConfig.VACUUM_PULL_BASE, GameConfig.VACUUM_PULL_PER_GRIP, GameConfig.VACUUM_PULL_MIN, grip)
				local strength = pull * (1 - d / GameConfig.VACUUM_PULL_RADIUS) + 4
				push(plr, hrp, diff.Unit * strength + Vector3.new(0, 7, 0))
			end
		end
	end
end

local function updateStove(dt: number)
	if room ~= "KITCHEN" then
		return
	end
	stoveTimer -= dt
	if stoveTimer <= 0 then
		stoveHot = not stoveHot
		stoveTimer = if stoveHot then GameConfig.STOVE_ON_SEC else GameConfig.STOVE_OFF_SEC
		for _, b in ipairs(burners) do
			b.part.Color = if stoveHot then Color3.fromRGB(248, 113, 113) else Color3.fromRGB(127, 29, 29)
			local l = b.part:FindFirstChildOfClass("PointLight")
			if l then
				l.Enabled = stoveHot
			end
		end
	end
	if not stoveHot then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = hrpOf(plr)
		local st = pstate[plr.UserId]
		if hrp and st and not st.inLobby then
			for _, b in ipairs(burners) do
				if inZone(b.zone, hrp.Position) then
					st.hp -= GameConfig.STOVE_DPS * dt
					if st.stoveMsgCd <= 0 then
						st.stoveMsgCd = 1.2
						ToyRoomSurvivalService.notify(plr, "msg_burned", {})
						push(plr, hrp, Vector3.new(0, 34, 0))
						fx(plr, "flash", 0.5)
					end
					if st.hp <= 0 then
						damage(plr, 0, "")
					end
					break
				end
			end
		end
	end
end

local function updateKeys(dt: number, plr: Player, hrp: BasePart)
	for _, k in ipairs(keys) do
		if k.cd <= 0 then
			local lp = k.base:PointToObjectSpace(hrp.Position)
			local top = k.part.Size.Y / 2
			if math.abs(lp.X) <= 2.1 and math.abs(lp.Z) <= 2.1 and lp.Y > top and lp.Y < top + 3.6 and hrp.AssemblyLinearVelocity.Y <= 2 then
				k.cd = GameConfig.KEY_COOLDOWN
				local down = k.base * CFrame.new(0, -GameConfig.KEY_PRESS_DEPTH, 0)
				local tw = TweenService:Create(k.part, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = down })
				tw:Play()
				tw.Completed:Once(function()
					TweenService:Create(k.part, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = k.base }):Play()
				end)
				local click = k.part:FindFirstChild("KeyClick")
				if click and click:IsA("Sound") then
					click.PlaybackSpeed = 0.85 + (tonumber(string.match(k.part.Name, "%d+")) or 1) * 0.03
					click:Play()
				end
				push(plr, hrp, Vector3.new(0, GameConfig.KEY_BOUNCE, 0) - Vector3.new(0, math.min(0, hrp.AssemblyLinearVelocity.Y), 0))
				makeNoise(plr, k.part.Position, GameConfig.NOISE_KEY, false)
				bump(plr, "keyPresses", 1)
				return
			end
		end
	end
	local _ = dt
end

local function updatePlayers(dt: number)
	local pillow = zoneOf("Zone_Bounce_Pillow")
	local toaster = zoneOf("Zone_Bounce_Toaster")
	local rulerTop = zoneOf("Zone_RulerTop")
	local rulerBottom = zoneOf("Zone_RulerBottom")
	local rulerPath = zoneOf("Zone_RulerPath")
	local safeLobby = zoneOf("Zone_SafeLobby")
	for _, plr in ipairs(Players:GetPlayers()) do
		local st = pstate[plr.UserId]
		local hrp = hrpOf(plr)
		if st and hrp then
			if st.inLobby and safeLobby and not inZone(safeLobby, hrp.Position) then
				st.inLobby = false
				if not activeRunStarted and collectedCount() == 0 then
					runStartClock = clockNow
					activeRunStarted = true
				end
			end
			st.grappleCd = math.max(0, st.grappleCd - dt)
			st.bandCd = math.max(0, st.bandCd - dt)
			st.catHitCd = math.max(0, st.catHitCd - dt)
			st.bounceCd = math.max(0, st.bounceCd - dt)
			st.pullCd = math.max(0, st.pullCd - dt)
			st.suckCd = math.max(0, st.suckCd - dt)
			st.stoveMsgCd = math.max(0, st.stoveMsgCd - dt)
			st.noise = math.max(0, st.noise - GameConfig.NOISE_DECAY_PER_SEC * dt)
			local pos = hrp.Position
			local vy = hrp.AssemblyLinearVelocity.Y
			-- tiếp đất mạnh → tiếng ồn
			if st.lastVy < -GameConfig.LANDING_FALL_SPEED and vy > -8 then
				makeNoise(plr, pos, GameConfig.NOISE_LANDING * math.min(1.5, -st.lastVy / GameConfig.LANDING_FALL_SPEED), true)
			end
			st.lastVy = vy
			if room == "BEDROOM" then
				updateKeys(dt, plr, hrp)
				if pillow and st.bounceCd <= 0 and inZone(pillow, pos) and vy < 4 then
					st.bounceCd = 0.5
					push(plr, hrp, Vector3.new(0, GameConfig.PILLOW_BOUNCE - math.min(0, vy), 0))
				end
				if rulerTop and inZone(rulerTop, pos) then
					st.rulerStart = clockNow
				end
				if rulerPath and inZone(rulerPath, pos) then
					local downhill = -rulerPath.cf.LookVector
					if hrp.AssemblyLinearVelocity:Dot(downhill) > 2 then
						push(plr, hrp, downhill * GameConfig.RULER_BOOST * dt)
					end
				end
				if rulerBottom and st.rulerStart > 0 and inZone(rulerBottom, pos) then
					if clockNow - st.rulerStart <= GameConfig.RULER_MAX_SEC then
						DataProfileService.addCoins(plr, GameConfig.RULER_REWARD, totalCoinMultiplier(plr), Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "ruler_ride")
						bump(plr, "rulerRides", 1)
						ToyRoomSurvivalService.notify(plr, "msg_ruler_ride", { GameConfig.RULER_REWARD })
					end
					st.rulerStart = 0
				end
			elseif toaster and st.bounceCd <= 0 and inZone(toaster, pos) and vy < 4 then
				st.bounceCd = 0.6
				push(plr, hrp, Vector3.new(0, GameConfig.TOASTER_BOUNCE - math.min(0, vy), 0))
				makeNoise(plr, pos, 0.5, false)
			end
		end
	end
end

local function updateGoldButtons()
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = hrpOf(plr)
		local st = pstate[plr.UserId]
		if hrp and st and MovementValidator.canInteract(st.mv, clockNow) then
			for _, g in ipairs(golds) do
				if g.room == room and not g.taken and (hrp.Position - g.part.Position).Magnitude <= GameConfig.GOLD_BUTTON_RADIUS then
					g.taken = true
					g.part.Transparency = 1
					DataProfileService.addCoins(plr, GameConfig.GOLD_BUTTON_REWARD, totalCoinMultiplier(plr), Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "gold_button")
					bump(plr, "goldButtons", 1)
					ToyRoomSurvivalService.notify(plr, "msg_gold_button", { GameConfig.GOLD_BUTTON_REWARD, goldLeft() })
				end
			end
		end
	end
end

local function antiCheat()
	for _, plr in ipairs(Players:GetPlayers()) do
		local st = pstate[plr.UserId]
		local hrp = hrpOf(plr)
		if st and hrp then
			local p = hrp.Position
			local verdict = MovementValidator.sample(st.mv, AC_PARAMS, p.X, p.Y, p.Z, clockNow)
			if verdict == "snapback" then
				local char = plr.Character
				if char then
					char:PivotTo(CFrame.new(st.mv.x, st.mv.y, st.mv.z))
				end
				ToyRoomSurvivalService.notify(plr, "msg_cheat", {})
			end
		end
	end
end

function ToyRoomSurvivalService.heartbeat(dt: number)
	clockNow += dt
	for _, k in ipairs(keys) do
		if k.cd > 0 then
			k.cd = math.max(0, k.cd - dt)
		end
	end
	if phase ~= "ESCAPED" then
		vacuumTimer -= dt
		if vacuumTimer <= 0 then
			if vacuumActive then
				vacuumActive = false
				phase = "SCAVENGE"
				vacuumTimer = GameConfig.VACUUM_INTERVAL
			else
				vacuumActive = true
				phase = "VACUUM_WARNING"
				vacuumTimer = GameConfig.VACUUM_DURATION_SEC
				local spec = GameConfig.ROOMS[room]
				notifyAllWith(function(lang: Lang): string
					return Localization.fmt(lang, "msg_cleaner_on", { if lang == "vi" then spec.cleanerVi else spec.cleanerEn })
				end)
			end
		end
	end
	updatePlayers(dt)
	updateStove(dt)
	updateCleaner(dt)
	updateCat(dt)
	acAccum += dt
	if acAccum >= GameConfig.AC_SAMPLE_SEC then
		acAccum = 0
		antiCheat()
	end
	goldAccum += dt
	if goldAccum >= 0.1 then
		goldAccum = 0
		updateGoldButtons()
	end
	syncAccum += dt
	if syncAccum >= 0.4 then
		syncAccum = 0
		syncAll()
	end
end

-- Dành cho kiểm thử/QA trong Studio
function ToyRoomSurvivalService.debugState(): { room: RoomId, phase: SurvivalPhase, collected: number }
	return { room = room, phase = phase, collected = collectedCount() }
end

return ToyRoomSurvivalService
