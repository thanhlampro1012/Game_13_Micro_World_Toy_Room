--!strict
-- tests/run.luau · Unit test + fuzz test cho logic thuần của Game 13 (chạy: luau tests/run.luau)
-- Pha 5.1: fuzz GrappleHook / CollectPart chống teleport hack nằm ở nhóm "MovementValidator".

local CatBrain = require("../src/server/CatBrain")
local GrappleMath = require("../src/server/GrappleMath")
local MovementValidator = require("../src/server/MovementValidator")
local Progression = require("../src/shared/Progression")
local HudLayout = require("../src/client/HudLayout")
local SecurityGuard = require("../src/server/SecurityGuard")
local GameConfig = require("../src/shared/GameConfig")

local passed, failed = 0, 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " → " .. tostring(err))
	end
end

local function expect(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function near(a: number, b: number, eps: number, msg: string)
	if math.abs(a - b) > eps then
		error(string.format("%s: %.4f ≠ %.4f (±%.4f)", msg, a, b, eps), 2)
	end
end

-- RNG cố định để fuzz lặp lại được
local seed = 1313
local function rnd(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end
local function rr(a: number, b: number): number
	return a + (b - a) * rnd()
end

---------------------------------------------------------------- SecurityGuard (Pha 5.1: tham số remote)
test("SecurityGuard: fuzz 5000 tham số remote chỉ nhận chuỗi ngắn sạch", function()
	local samples: { unknown } = { nil, true, false, 0, -1, 1e308, {}, { "a" }, "", string.rep("A", 33), "ok\0x", "tab\tx", "line\nx", "\27[31m" }
	for _, v in ipairs(samples) do
		expect(not SecurityGuard.isSafeShortString(v, 32), "nhận nhầm giá trị xấu: " .. tostring(v))
	end
	expect(SecurityGuard.isSafeShortString("TINYROOM13", 32), "từ chối mã hợp lệ")
	expect(SecurityGuard.isSafeShortString("Mèo Boss", 32), "từ chối chữ có dấu")
	for _ = 1, 5000 do
		local n = math.floor(rr(0, 48))
		local bytes: { string } = {}
		local bad = false
		for _ = 1, n do
			local b = math.floor(rr(0, 256))
			if b < 32 or b == 127 then
				bad = true
			end
			table.insert(bytes, string.char(b))
		end
		local s = table.concat(bytes)
		local ok = SecurityGuard.isSafeShortString(s, 32)
		if ok then
			expect(#s > 0 and #s <= 32 and not bad, "lọt chuỗi bẩn dài " .. tostring(#s))
		end
	end
end)

test("SecurityGuard: rate limit trượt không bao giờ vượt giới hạn (giả lập 20s spam)", function()
	local now = 0
	SecurityGuard.setClockForTests(function(): number
		return now
	end)
	local plr = ({ UserId = 77 } :: unknown) :: Player
	local allowedAt: { number } = {}
	for _ = 1, 2000 do
		now += rr(0.002, 0.03)
		if SecurityGuard.checkRateLimit(plr, "shop", 0.25, 3) then
			table.insert(allowedAt, now)
		end
	end
	expect(#allowedAt > 10, "chặn cả người chơi bình thường")
	for i = 2, #allowedAt do
		expect(allowedAt[i] - allowedAt[i - 1] >= 0.25 - 1e-9, "vượt minCd")
	end
	for i = 4, #allowedAt do
		expect(allowedAt[i] - allowedAt[i - 3] >= 1.0 - 1e-9, "quá 3 lần trong 1 giây")
	end
	SecurityGuard.cleanupPlayer(77)
	expect(SecurityGuard.checkRateLimit(plr, "shop", 0.25, 3), "cleanup không xoá trạng thái")
	SecurityGuard.setClockForTests(os.clock)
end)

---------------------------------------------------------------- Progression
test("Progression: giá nâng cấp & cấp tối đa", function()
	local spec = { baseCost = 160, stepCost = 130, maxLevel = 5 }
	expect(Progression.upgradeCost(spec, 0) == 160, "lv0")
	expect(Progression.upgradeCost(spec, 4) == 680, "lv4")
	expect(Progression.upgradeCost(spec, 5) == nil, "max → nil")
end)

test("Progression: chỉ số theo cấp bị kẹp 0..5", function()
	expect(Progression.grappleRange(68, 14, 9) == 68 + 70, "range kẹp")
	expect(Progression.grappleCooldown(2.0, 0.8, 5) >= 0.8, "cd tối thiểu")
	near(Progression.bandCooldown(3.2, 1.2, 99), 1.95, 1e-9, "band cd")
	expect(Progression.vacuumPull(22, 2.5, 8, 5) == 9.5, "pull lv5")
	near(Progression.noiseMultiplier(5), 0.4, 1e-9, "noise lv5")
	expect(Progression.noiseMultiplier(0) == 1, "noise lv0")
end)

test("Progression: chuỗi điểm danh", function()
	local s, ok = Progression.nextStreak(100, 100, 3, 7)
	expect(not ok and s == 3, "cùng ngày không nhận")
	s, ok = Progression.nextStreak(99, 100, 3, 7)
	expect(ok and s == 4, "liên tiếp +1")
	s, ok = Progression.nextStreak(99, 100, 7, 7)
	expect(ok and s == 1, "vòng lại ngày 1")
	s, ok = Progression.nextStreak(90, 100, 5, 7)
	expect(ok and s == 1, "đứt chuỗi")
end)

test("Progression: thành tựu chỉ mở một lần", function()
	local list = { { id = "a", stat = "escapes", goal = 1 }, { id = "b", stat = "escapes", goal = 10 } }
	local got = Progression.newAchievements({ escapes = 3 }, list, {})
	expect(#got == 1 and got[1] == "a", "mở a")
	got = Progression.newAchievements({ escapes = 30 }, list, { a = true })
	expect(#got == 1 and got[1] == "b", "chỉ còn b")
	expect(Progression.questProgress({ goldButtons = 99 }, "goldButtons", 8) == 8, "kẹp goal")
end)

test("Progression: FriendBonus (+10%/bạn, tối đa +30%), GraphicsQuality (1..3) & formatEscapeTime", function()
	expect(Progression.friendBonusPct(-2) == 0, "âm → 0%")
	expect(Progression.friendBonusPct(0) == 0, "0 bạn → 0%")
	expect(Progression.friendBonusPct(1) == 10, "1 bạn → 10%")
	expect(Progression.friendBonusPct(2) == 20, "2 bạn → 20%")
	expect(Progression.friendBonusPct(3) == 30, "3 bạn → 30%")
	expect(Progression.friendBonusPct(7) == 30, "kẹp tối đa 30%")
	near(Progression.friendCoinMultiplier(0), 1.0, 1e-9, "mult 0")
	near(Progression.friendCoinMultiplier(2), 1.2, 1e-9, "mult 2")
	near(Progression.friendCoinMultiplier(5), 1.3, 1e-9, "mult cap")
	expect(Progression.clampGraphicsQuality(0) == 1, "gfx min 1")
	expect(Progression.clampGraphicsQuality(1) == 1, "gfx 1")
	expect(Progression.clampGraphicsQuality(2.8) == 2, "gfx floor 2")
	expect(Progression.clampGraphicsQuality(3) == 3, "gfx 3")
	expect(Progression.clampGraphicsQuality(9) == 3, "gfx max 3")
	expect(Progression.formatEscapeTime(0) == "--:--", "time 0")
	expect(Progression.formatEscapeTime(-10) == "--:--", "time âm")
	expect(Progression.formatEscapeTime(38.5) == "00:38.5", "38.5s")
	expect(Progression.formatEscapeTime(125.4) == "02:05.4", "125.4s")
end)

---------------------------------------------------------------- GrappleMath
test("GrappleMath: không bao giờ chọn móc ngoài tầm (fuzz 3000)", function()
	for _ = 1, 3000 do
		local anchors = {}
		for i = 1, 6 do
			anchors[i] = { x = rr(-60, 60), y = rr(0, 60), z = rr(-60, 60) }
		end
		local pos = { x = rr(-60, 60), y = rr(0, 45), z = rr(-60, 60) }
		local range = rr(30, 140)
		local idx = GrappleMath.chooseAnchor(pos, anchors, range)
		if idx then
			local a = anchors[idx]
			local d = math.sqrt((a.x - pos.x) ^ 2 + (a.y - pos.y) ^ 2 + (a.z - pos.z) ^ 2)
			expect(d <= range + 1e-9 and d > 4, "móc ngoài tầm")
		else
			for _, a in ipairs(anchors) do
				local d = math.sqrt((a.x - pos.x) ^ 2 + (a.y - pos.y) ^ 2 + (a.z - pos.z) ^ 2)
				expect(not (d <= range and d > 4), "bỏ sót móc hợp lệ")
			end
		end
	end
end)

test("GrappleMath: ưu tiên móc cao hơn", function()
	local pos = { x = 0, y = 0, z = 0 }
	local idx = GrappleMath.chooseAnchor(pos, { { x = 10, y = 0, z = 0 }, { x = 0, y = 30, z = -10 } }, 68)
	expect(idx == 2, "phải chọn móc cao")
end)

test("GrappleMath: quỹ đạo bay tới đúng điểm trên móc", function()
	for _ = 1, 500 do
		local from = { x = rr(-50, 50), y = rr(0, 30), z = rr(-50, 50) }
		local to = { x = rr(-50, 50), y = rr(20, 50), z = rr(-50, 50) }
		local vel, t = GrappleMath.launchVelocity(from, to, 196.2, 4)
		local p = GrappleMath.positionAt(from, vel, 196.2, t)
		near(p.x, to.x, 1e-6, "x")
		near(p.y, to.y + 4, 1e-6, "y")
		near(p.z, to.z, 1e-6, "z")
		expect(t >= 0.45 and t <= 1.05, "thời gian bay")
	end
end)

---------------------------------------------------------------- CatBrain
local ZONE = { cx = 9, cz = 26, hx = 15, hz = 20, floorY = 0.3 }
local PARAMS = {
	hearThreshold = 0.32,
	hearRadius = 80,
	stalkSec = 2.4,
	stalkSpeed = 10,
	pounceRange = 26,
	pounceTime = 0.75,
	pounceHeight = 10,
	recoverSec = 2.2,
	patrolSpeed = 0.42,
	walkSpeed = 16,
	chaseSpeed = 24,
}

test("CatBrain: tuần tra luôn nằm trong vùng", function()
	local b = CatBrain.new(ZONE, PARAMS)
	for _ = 1, 3000 do
		CatBrain.step(b, 1 / 30, nil)
		expect(math.abs(b.pos.x - ZONE.cx) <= ZONE.hx + 0.01 and math.abs(b.pos.z - ZONE.cz) <= ZONE.hz + 0.01, "ra ngoài vùng")
		expect(b.state == "PATROL", "đổi trạng thái khi không có tiếng")
	end
end)

test("CatBrain: tiếng nhỏ/xa bị bỏ qua, tiếng to gần thì rình", function()
	local b = CatBrain.new(ZONE, PARAMS)
	expect(not CatBrain.hear(b, { x = b.pos.x + 70, y = 0, z = b.pos.z, loudness = 0.9, sourceId = 1 }), "xa không nghe")
	expect(not CatBrain.hear(b, { x = b.pos.x + 5, y = 0, z = b.pos.z, loudness = 0.2, sourceId = 1 }), "nhỏ không nghe")
	expect(CatBrain.hear(b, { x = b.pos.x + 20, y = 0, z = b.pos.z, loudness = 0.9, sourceId = 7 }), "to & gần phải nghe")
	expect(b.state == "STALK" and b.targetId == 7, "rình đúng người")
end)

test("CatBrain: rình → vồ → hồi sức → tuần tra, vồ trúng điểm mục tiêu", function()
	local b = CatBrain.new(ZONE, PARAMS)
	local target = { x = b.pos.x + 40, y = 0.3 + 1.6, z = b.pos.z }
	CatBrain.hear(b, { x = target.x, y = target.y, z = target.z, loudness = 1, sourceId = 3 })
	local landed: CatBrain.StepEvent? = nil
	local sawPounce = false
	for _ = 1, 600 do
		local evs = CatBrain.step(b, 1 / 60, target)
		for _, e in ipairs(evs) do
			if e.kind == "pounce_start" then
				sawPounce = true
			elseif e.kind == "pounce_land" then
				landed = e
			end
		end
		if landed then
			break
		end
	end
	expect(sawPounce, "không vồ")
	local l = landed :: CatBrain.StepEvent
	near(l.x, target.x, 0.01, "vồ lệch x")
	near(l.z, target.z, 0.01, "vồ lệch z")
	expect(l.targetId == 3, "sai mục tiêu")
	expect(b.state == "RECOVER", "phải hồi sức")
	expect(not CatBrain.hear(b, { x = b.pos.x + 3, y = b.pos.y, z = b.pos.z, loudness = 1.5, sourceId = 4 }), "đang liếm lông vẫn nghe")
	expect(b.state == "RECOVER", "tiếng ồn làm gián đoạn hồi sức")
	for _ = 1, 200 do
		CatBrain.step(b, 1 / 60, nil)
	end
	expect(b.state == "PATROL", "phải quay lại tuần tra")
end)

test("CatBrain: rình tối đa stalkSec rồi buộc vồ", function()
	local b = CatBrain.new(ZONE, PARAMS)
	local far = { x = b.pos.x + 75, y = 1.9, z = b.pos.z }
	CatBrain.hear(b, { x = b.pos.x + 25, y = 1.9, z = b.pos.z, loudness = 1, sourceId = 2 })
	local t = 0
	while b.state == "STALK" and t < 10 do
		CatBrain.step(b, 1 / 60, far)
		t += 1 / 60
	end
	expect(b.state == "POUNCE", "không vồ")
	expect(t <= PARAMS.stalkSec + 0.05, "rình quá lâu")
end)

test("CatBrain: bị dây chun dụ thì bỏ qua tiếng ồn", function()
	local b = CatBrain.new(ZONE, PARAMS)
	CatBrain.distract(b, { x = ZONE.cx, y = 0, z = ZONE.cz + 10 }, 7)
	expect(not CatBrain.hear(b, { x = b.pos.x, y = 0, z = b.pos.z, loudness = 1, sourceId = 9 }), "vẫn nghe khi mải chơi")
	local ended = false
	for _ = 1, 60 * 8 do
		for _, e in ipairs(CatBrain.step(b, 1 / 60, nil)) do
			if e.kind == "distract_end" then
				ended = true
			end
		end
	end
	expect(ended and b.state == "PATROL", "không hết mải chơi")
end)

test("CatBrain: đổi phòng đặt mèo vào vùng mới", function()
	local b = CatBrain.new(ZONE, PARAMS)
	local kz = { cx = 304, cz = 6, hx = 28, hz = 20, floorY = 0 }
	CatBrain.setZone(b, kz)
	expect(math.abs(b.pos.x - 304) <= 28 and b.state == "PATROL", "sai vùng")
end)

---------------------------------------------------------------- MovementValidator (Pha 5.1 fuzz)
local AC = { maxSpeed = 42, fallSpeed = 260, tolerance = 6, lockSec = 1.5, snapbackDist = 45 }

test("MovementValidator: 2000 quỹ đạo hợp lệ không bao giờ bị gắn cờ", function()
	for run = 1, 2000 do
		local s = MovementValidator.new()
		local x, y, z, t = rr(-50, 50), rr(0, 30), rr(-50, 50), 0
		local vy = 0
		MovementValidator.reset(s, x, y, z, t)
		for _ = 1, 40 do
			local dt = rr(0.05, 0.25) -- gói mạng đến lệch nhịp
			local sp = rr(0, 18)
			local ang = rr(0, math.pi * 2)
			x += math.cos(ang) * sp * dt
			z += math.sin(ang) * sp * dt
			if rnd() < 0.1 and vy == 0 then
				vy = 50 -- nhảy
			end
			if rnd() < 0.05 then
				-- server cấp lực (móc kẹp / gối nảy): cho phép tốc độ cao trong 1.6s
				MovementValidator.allow(s, t, 1.6, 170)
				local burst = rr(60, 150)
				x += burst * dt
				y += burst * 0.6 * dt
			end
			vy -= 196.2 * dt
			y = math.max(0, y + vy * dt)
			if y == 0 then
				vy = 0
			end
			t += dt
			local verdict = MovementValidator.sample(s, AC, x, y, z, t)
			if verdict ~= "ok" then
				error(string.format("run %d bị gắn cờ sai (%s)", run, verdict))
			end
		end
	end
end)

test("MovementValidator: dịch chuyển tức thời luôn bị bắt & khoá nhặt đồ", function()
	for _ = 1, 2000 do
		local s = MovementValidator.new()
		MovementValidator.reset(s, 0, 2, 30, 0)
		local jump = rr(60, 400)
		local ang = rr(0, math.pi * 2)
		local verdict = MovementValidator.sample(s, AC, math.cos(ang) * jump, rr(0, 50), 30 + math.sin(ang) * jump, 0.1)
		expect(verdict ~= "ok", "lọt teleport " .. tostring(jump))
		expect(not MovementValidator.canInteract(s, 0.2), "không khoá tương tác")
		expect(MovementValidator.canInteract(s, 0.1 + AC.lockSec + 0.01), "khoá vĩnh viễn")
	end
end)

test("MovementValidator: teleport xa thì giữ vị trí hợp lệ cũ (CollectPart dùng vị trí này)", function()
	local s = MovementValidator.new()
	MovementValidator.reset(s, 0, 2, 30, 0)
	-- kẻ gian dịch chuyển tới cạnh linh kiện trên bậu cửa sổ
	local verdict = MovementValidator.sample(s, AC, 0, 45, -52, 0.1)
	expect(verdict == "snapback", "phải kéo về")
	expect(s.x == 0 and s.y == 2 and s.z == 30, "vị trí hợp lệ bị ghi đè")
	-- yêu cầu nhặt đồ dùng vị trí hợp lệ → quá xa linh kiện
	local d = math.sqrt((s.x - 0) ^ 2 + (s.y - 45) ^ 2 + (s.z + 52) ^ 2)
	expect(d > 18, "vẫn trong tầm nhặt")
end)

test("MovementValidator: lực đẩy hết hạn thì giới hạn trở lại", function()
	local s = MovementValidator.new()
	MovementValidator.reset(s, 0, 0, 0, 0)
	MovementValidator.allow(s, 0, 1.6, 170)
	expect(MovementValidator.sample(s, AC, 15, 5, 0, 0.1) == "ok", "trong cửa sổ cho phép")
	expect(MovementValidator.sample(s, AC, 15 + 15, 5, 0, 2.5) == "ok", "đi bộ sau đó")
	expect(MovementValidator.sample(s, AC, 30 + 30, 5, 0, 2.6) ~= "ok", "hết hạn vẫn cho bay nhanh")
end)

test("MovementValidator: số lần vi phạm giảm dần khi chơi sạch", function()
	local s = MovementValidator.new()
	MovementValidator.reset(s, 0, 0, 0, 0)
	MovementValidator.sample(s, AC, 300, 0, 0, 0.1)
	expect(s.strikes == 1, "đếm vi phạm")
	local t = 0.1
	for _ = 1, 150 do
		t += 0.1
		MovementValidator.sample(s, AC, s.x, s.y, s.z, t)
	end
	expect(s.strikes == 0, "không giảm")
end)

---------------------------------------------------------------- HudLayout (Pha 4.1)
local SIZES = { { 320, 568 }, { 360, 740 }, { 392, 844 }, { 844, 390 }, { 740, 360 }, { 768, 1024 }, { 1024, 768 }, { 1366, 768 }, { 1920, 1080 } }

local function inside(r: HudLayout.Rect, w: number, h: number): boolean
	return r.x >= 0 and r.y >= 0 and r.x + r.w <= w and r.y + r.h <= h
end

test("HudLayout: mọi khối nằm trong màn hình, nút ≥ 44px (9 cỡ × cảm ứng/chuột)", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			local w, h = sz[1], sz[2]
			local L = HudLayout.compute(w, h, touch, 0)
			local tag = string.format("%dx%d touch=%s", w, h, tostring(touch))
			for _, r in ipairs({ L.topBar, L.banner, L.toast, L.noiseRect, L.modal }) do
				expect(inside(r, w, h), tag .. " tràn màn hình")
			end
			expect(#L.actions == 3, tag .. " thiếu nút")
			for i, a in ipairs(L.actions) do
				expect(inside(a, w, h), tag .. " nút tràn")
				expect(a.w >= 44 and a.h >= 44, tag .. " nút quá nhỏ")
				for j = i + 1, 3 do
					expect(not HudLayout.overlaps(a, L.actions[j]), tag .. " nút đè nhau")
				end
				for _, z in ipairs(L.reserved) do
					expect(not HudLayout.overlaps(a, z), tag .. " đè cần điều khiển / nút nhảy")
				end
				expect(not HudLayout.overlaps(a, L.topBar), tag .. " đè thanh trên")
			end
			for _, b in ipairs(L.topButtons) do
				expect(b.w >= 44 and b.h >= 44, tag .. " nút thanh trên nhỏ")
				expect(b.x >= 0 and b.x + b.w <= L.topBar.w and b.y + b.h <= L.topBar.h, tag .. " nút thanh trên tràn")
			end
		end
	end
end)

test("HudLayout: có thanh Roblox (inset 36/58px) vẫn không tràn, modal nằm dưới thanh trên & đủ cao", function()
	for _, inset in ipairs({ 36, 58 }) do
		for _, sz in ipairs(SIZES) do
			for _, touch in ipairs({ true, false }) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d inset=%d touch=%s", w, h, inset, tostring(touch))
				expect(L.topBar.y >= inset, tag .. " thanh trên đè thanh Roblox")
				for _, r in ipairs({ L.topBar, L.banner, L.toast, L.noiseRect, L.catRect, L.modal }) do
					expect(inside(r, w, h), tag .. " tràn màn hình")
				end
				expect(L.modal.y >= L.topBar.y + L.topBar.h, tag .. " modal đè thanh trên")
				expect(L.modal.h >= 200, tag .. " modal quá thấp (" .. tostring(L.modal.h) .. ")")
				for _, a in ipairs(L.actions) do
					expect(inside(a, w, h), tag .. " nút tràn")
					for _, r in ipairs({ L.topBar, L.banner, L.noiseRect, L.catRect }) do
						expect(not HudLayout.overlaps(a, r), tag .. " nút đè HUD cố định")
					end
				end
			end
		end
	end
end)

test("Cân bằng: cú vồ của Mèo luôn né được khi phản xạ ≤ 0.35s", function()
	for _, reaction in ipairs({ 0.1, 0.2, 0.3, 0.35 }) do
		local run = (GameConfig.CAT_POUNCE_TIME - reaction) * GameConfig.WALK_SPEED
		expect(run > GameConfig.CAT_POUNCE_RADIUS + 0.5, string.format("trễ %.2fs chỉ chạy %.1f stud", reaction, run))
	end
	-- và vẫn đủ nguy hiểm: đứng yên thì chắc chắn bị trúng
	expect(GameConfig.CAT_POUNCE_RADIUS >= 6, "bán kính vồ quá nhỏ")
end)

test("HudLayout: màn ≤ 392px dùng 2 hàng thanh trên", function()
	local L = HudLayout.compute(392, 844, true, 0)
	expect(L.narrow and L.topRows == 2, "phải 2 hàng")
	local W = HudLayout.compute(1366, 768, false, 0)
	expect(not W.narrow and W.topRows == 1, "màn rộng 1 hàng")
end)

print(string.format("Luau tests: %d passed, %d failed", passed, failed))
for _, f in ipairs(failures) do
	print("  ✗ " .. f)
end
if failed > 0 then
	error(string.format("%d test thất bại", failed))
end
