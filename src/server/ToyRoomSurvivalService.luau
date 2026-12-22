--!strict
-- src/server/ToyRoomSurvivalService.luau
-- Gameplay: Móc kẹp giấy đu lên bàn khổng lồ, Ná dây chun dụ Mèo Boss, né Máy Hút Bụi, gom 4 linh kiện Máy Phóng To

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local GameTypes = require(Shared:WaitForChild("GameTypes"))

local DataProfileService = require(script.Parent:WaitForChild("DataProfileService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))

type SurvivalPhase = GameTypes.SurvivalPhase
type PartItemState = GameTypes.PartItemState
type StatePayload = GameTypes.StatePayload

export type RemotesBundle = {
	stateSync: RemoteEvent,
	toastNotify: RemoteEvent,
}

local ToyRoomSurvivalService = {}

local mapRef: Folder? = nil
local remotesRef: RemotesBundle? = nil
local phase: SurvivalPhase = "SCAVENGE"
local collected: { [string]: boolean } = {}
local vacuumTimer = GameConfig.VACUUM_INTERVAL
local vacuumActive = false
local catDistractedSec = 0.0
local clockAccum = 0.0
local syncAccum = 0.0

local playerHp: { [number]: number } = {}
local playerCatHitCd: { [number]: number } = {}
local playerGrappleCd: { [number]: number } = {}
local playerBandCd: { [number]: number } = {}
local playerLang: { [number]: "en" | "vi" } = {}

local bannerEn = "Collect 4 glowing parts & bring them to the Window Enlarger Machine!"
local bannerVi = "Thu thập 4 linh kiện phát sáng & mang lên Máy Phóng To trên bậu cửa sổ!"

local function resetRun()
	collected = {}
	phase = "SCAVENGE"
	vacuumTimer = GameConfig.VACUUM_INTERVAL
	vacuumActive = false
	catDistractedSec = 0
	if mapRef then
		for _, spec in ipairs(GameConfig.PARTS) do
			local pObj = mapRef:FindFirstChild("Part_" .. spec.id)
			if pObj and pObj:IsA("BasePart") then
				pObj.Transparency = 0
			end
		end
	end
end

local function collectedCount(): number
	local n = 0
	for _, flag in pairs(collected) do
		if flag then
			n += 1
		end
	end
	return n
end

local function notifyAll(enMsg: string, viMsg: string)
	if not remotesRef then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local msg = if (playerLang[plr.UserId] or "en") == "vi" then viMsg else enMsg
		remotesRef.toastNotify:FireClient(plr, msg)
	end
end

local function buildPartStates(): { PartItemState }
	local out: { PartItemState } = {}
	for _, spec in ipairs(GameConfig.PARTS) do
		table.insert(out, {
			id = spec.id,
			nameEn = spec.nameEn,
			nameVi = spec.nameVi,
			collected = collected[spec.id] == true,
		})
	end
	return out
end

local function syncPlayer(plr: Player)
	if not remotesRef then
		return
	end
	local prof = DataProfileService.get(plr)
	local payload: StatePayload = {
		phase = phase,
		phaseTimer = math.max(0, math.ceil(vacuumTimer)),
		collectedCount = collectedCount(),
		totalParts = #GameConfig.PARTS,
		vacuumActive = vacuumActive,
		catDistractedSec = math.max(0, math.ceil(catDistractedSec)),
		parts = buildPartStates(),
		playerData = {
			coins = prof.coins,
			escapes = prof.escapes,
			hp = math.floor(playerHp[plr.UserId] or GameConfig.STARTING_HP),
			grappleCooldown = math.max(0, math.ceil((playerGrappleCd[plr.UserId] or 0) * 10) / 10),
			bandCooldown = math.max(0, math.ceil((playerBandCd[plr.UserId] or 0) * 10) / 10),
			upgrades = prof.upgrades,
			dailyQuestProgress = prof.dailyQuestProgress,
			dailyQuestGoal = GameConfig.DAILY_QUEST_GOAL,
			dailyQuestClaimed = prof.dailyQuestClaimed,
		},
		bannerEn = bannerEn,
		bannerVi = bannerVi,
	}
	remotesRef.stateSync:FireClient(plr, payload)
end

local function syncAll()
	for _, plr in ipairs(Players:GetPlayers()) do
		syncPlayer(plr)
	end
end

function ToyRoomSurvivalService.init(mapFolder: Folder, remotes: RemotesBundle)
	mapRef = mapFolder
	remotesRef = remotes
	resetRun()
end

function ToyRoomSurvivalService.onCharacterAdded(plr: Player)
	playerHp[plr.UserId] = GameConfig.STARTING_HP
	local char = plr.Character
	if char then
		pcall(function()
			char:ScaleTo(0.55)
		end)
	end
end

function ToyRoomSurvivalService.onPlayerAdded(plr: Player)
	playerHp[plr.UserId] = GameConfig.STARTING_HP
	playerCatHitCd[plr.UserId] = 0
	playerGrappleCd[plr.UserId] = 0
	playerBandCd[plr.UserId] = 0
	ToyRoomSurvivalService.onCharacterAdded(plr)
	syncPlayer(plr)
end

function ToyRoomSurvivalService.onPlayerRemoving(userId: number)
	playerHp[userId] = nil
	playerCatHitCd[userId] = nil
	playerGrappleCd[userId] = nil
	playerBandCd[userId] = nil
	playerLang[userId] = nil
end

function ToyRoomSurvivalService.setLanguage(plr: Player, lang: "en" | "vi")
	playerLang[plr.UserId] = lang
	syncPlayer(plr)
end

function ToyRoomSurvivalService.distractCat(extraSec: number)
	catDistractedSec = math.max(catDistractedSec, GameConfig.CAT_DISTRACT_SEC + extraSec)
	bannerEn = "Cat Boss distracted by rubberband toy! (" .. tostring(math.ceil(catDistractedSec)) .. "s)"
	bannerVi = "Mèo Boss bị phân tâm bởi dây chun! (" .. tostring(math.ceil(catDistractedSec)) .. "s)"
	notifyAll(bannerEn, bannerVi)
	syncAll()
end

function ToyRoomSurvivalService.handleGrapple(plr: Player)
	if (playerGrappleCd[plr.UserId] or 0) > 0 then
		return
	end
	local char = plr.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (hrp and hrp:IsA("BasePart")) then
		return
	end
	local clipLvl = DataProfileService.get(plr).upgrades.long_clip or 0
	local maxRange = GameConfig.GRAPPLE_BASE_RANGE + clipLvl * 14
	local bestAnchor: Vector3? = nil
	local bestScore = -1000
	for _, anchor in ipairs(GameConfig.HOOK_ANCHORS) do
		local d = (anchor - hrp.Position).Magnitude
		if d <= maxRange and d > 4 then
			-- Ưu tiên móc cao hơn người chơi để leo từ sàn -> bàn -> cửa sổ mượt mà
			local heightBonus = math.max(0, anchor.Y - hrp.Position.Y) * 1.6
			local score = heightBonus - d * 0.45
			if score > bestScore then
				bestScore = score
				bestAnchor = anchor
			end
		end
	end
	if not bestAnchor then
		return
	end
	playerGrappleCd[plr.UserId] = math.max(0.8, GameConfig.GRAPPLE_COOLDOWN - clipLvl * 0.18)
	local dir = (bestAnchor - hrp.Position).Unit
	hrp:ApplyImpulse((dir * 75 + Vector3.new(0, 58, 0)) * hrp.AssemblyMass)
	syncPlayer(plr)
end

function ToyRoomSurvivalService.handleFireRubberband(plr: Player)
	if (playerBandCd[plr.UserId] or 0) > 0 then
		return
	end
	local bellLvl = DataProfileService.get(plr).upgrades.cat_bell or 0
	local bandLvl = DataProfileService.get(plr).upgrades.power_band or 0
	playerBandCd[plr.UserId] = math.max(1.2, GameConfig.BAND_COOLDOWN - bandLvl * 0.25)
	ToyRoomSurvivalService.distractCat(bellLvl * 1.2)
end

function ToyRoomSurvivalService.handleCollectOrBuild(plr: Player)
	local char = plr.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (hrp and hrp:IsA("BasePart")) then
		return
	end
	local myPos = hrp.Position
	local doublePass = MonetizationService.hasGamepass(plr, "double_coins")

	for _, spec in ipairs(GameConfig.PARTS) do
		if not collected[spec.id] and (myPos - spec.pos).Magnitude <= GameConfig.PART_GRAB_RANGE then
			collected[spec.id] = true
			DataProfileService.addCoins(plr, GameConfig.PART_REWARD, doublePass)
			if mapRef then
				local pObj = mapRef:FindFirstChild("Part_" .. spec.id)
				if pObj and pObj:IsA("BasePart") then
					pObj.Transparency = 0.85
				end
			end
			notifyAll(plr.DisplayName .. " found " .. spec.nameEn .. "!", plr.DisplayName .. " đã nhặt được " .. spec.nameVi .. "!")
			syncAll()
			return
		end
	end

	if collectedCount() >= #GameConfig.PARTS and (myPos - GameConfig.ENLARGER_POS).Magnitude <= GameConfig.MACHINE_RANGE then
		DataProfileService.addCoins(plr, GameConfig.ESCAPE_REWARD, doublePass)
		DataProfileService.recordEscape(plr)
		bannerEn = "ENLARGER ACTIVATED! Team escaped (+320 Coins)!"
		bannerVi = "MÁY PHÓNG TO ĐÃ KÍCH HOẠT! Thoát hiểm thành công (+320 Xu)!"
		notifyAll(bannerEn, bannerVi)
		phase = "ESCAPED"
		task.delay(4.0, function()
			resetRun()
			bannerEn = "New room cycle! Collect 4 glowing parts!"
			bannerVi = "Vòng chơi mới! Hãy thu thập 4 linh kiện phát sáng!"
			syncAll()
		end)
		syncAll()
	end
end

function ToyRoomSurvivalService.heartbeat(dt: number)
	clockAccum += dt
	if catDistractedSec > 0 then
		catDistractedSec = math.max(0, catDistractedSec - dt)
	end
	for uid, ccd in pairs(playerCatHitCd) do
		if ccd > 0 then
			playerCatHitCd[uid] = math.max(0, ccd - dt)
		end
	end
	for uid, cd in pairs(playerGrappleCd) do
		if cd > 0 then
			playerGrappleCd[uid] = math.max(0, cd - dt)
		end
	end
	for uid, cd in pairs(playerBandCd) do
		if cd > 0 then
			playerBandCd[uid] = math.max(0, cd - dt)
		end
	end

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
			notifyAll("VACUUM TORNADO ON FLOOR! Grapple onto the desk!", "MÁY HÚT BỤI BẬT LÊN! Móc kẹp giấy lên bàn học ngay!")
		end
	end

	-- Tuần tra Mèo Boss & Máy Hút Bụi
	if mapRef then
		if catDistractedSec <= 0 then
			local cx = math.sin(clockAccum * 0.4) * 32
			local cz = 22 + math.cos(clockAccum * 0.4) * 20
			local cBody = mapRef:FindFirstChild("CatBossBody")
			local cHead = mapRef:FindFirstChild("CatBossHead")
			if cBody and cBody:IsA("BasePart") then
				cBody.Position = Vector3.new(cx, 5, cz)
				for _, plr in ipairs(Players:GetPlayers()) do
					if (playerCatHitCd[plr.UserId] or 0) <= 0 then
						local ch = plr.Character
						local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
						if hrp and hrp:IsA("BasePart") and (hrp.Position - cBody.Position).Magnitude < 11.5 then
							playerCatHitCd[plr.UserId] = 2.0
							local diff = (hrp.Position - cBody.Position).Unit
							hrp:ApplyImpulse((diff * 45 + Vector3.new(0, 32, 0)) * hrp.AssemblyMass)
							local nextHp = (playerHp[plr.UserId] or GameConfig.STARTING_HP) - 25
							if nextHp <= 0 then
								playerHp[plr.UserId] = GameConfig.STARTING_HP
								hrp.CFrame = CFrame.new(0, 3, 32)
								notifyAll(plr.DisplayName .. " was swatted by the Cat! Respawned.", plr.DisplayName .. " bị Mèo Boss vồ trúng! Đã hồi sinh.")
							else
								playerHp[plr.UserId] = nextHp
								notifyAll(plr.DisplayName .. " hit by Cat Boss (-25 HP)!", plr.DisplayName .. " trúng đòn Mèo Boss (-25 HP)!")
							end
						end
					end
				end
			end
			if cHead and cHead:IsA("BasePart") then
				cHead.Position = Vector3.new(cx, 9, cz - 8)
			end
		end

		-- Gối Giường Khổng Lồ bật nảy người chơi lên cao
		for _, plr in ipairs(Players:GetPlayers()) do
			local ch = plr.Character
			local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				local p = hrp.Position
				if math.abs(p.X - 36) <= 13 and math.abs(p.Z - 16) <= 12 and p.Y >= 9.5 and p.Y <= 13.5 then
					if hrp.AssemblyLinearVelocity.Y < 4 then
						hrp:ApplyImpulse(Vector3.new(0, 52, 0) * hrp.AssemblyMass)
					end
				end
			end
		end

		local vBot = mapRef:FindFirstChild("VacuumBot")
		local vRing = mapRef:FindFirstChild("VacuumWarningRing")
		if vBot and vBot:IsA("BasePart") then
			local vx = math.cos(clockAccum * (if vacuumActive then 1.0 else 0.25)) * 34
			local vz = 16 + math.sin(clockAccum * (if vacuumActive then 1.0 else 0.25)) * 22
			vBot.Position = Vector3.new(vx, 2, vz)
			if vRing and vRing:IsA("BasePart") then
				vRing.Position = Vector3.new(vx, 0.25, vz)
				vRing.Transparency = if vacuumActive then 0.2 else 0.72
			end
			if vacuumActive then
				for _, plr in ipairs(Players:GetPlayers()) do
					local ch = plr.Character
					local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") else nil
					if hrp and hrp:IsA("BasePart") and hrp.Position.Y < 8 then
						local diff = vBot.Position - hrp.Position
						if diff.Magnitude < 28 and diff.Magnitude > 1 then
							local gripLvl = DataProfileService.get(plr).upgrades.grip_boots or 0
							local pull = math.max(8, 22 - gripLvl * 2.5)
							hrp:ApplyImpulse(diff.Unit * pull * dt * hrp.AssemblyMass)
						end
					end
				end
			end
		end
	end

	syncAccum += dt
	if syncAccum >= 0.4 then
		syncAccum = 0
		syncAll()
	end
end

return ToyRoomSurvivalService
