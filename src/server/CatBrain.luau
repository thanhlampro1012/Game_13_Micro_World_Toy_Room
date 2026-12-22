--!strict
-- src/server/CatBrain.luau
-- Pha 2.1 · Não Mèo Boss (logic THUẦN, không gọi API Roblox → chạy unit test bằng `luau`).
-- Máy trạng thái: PATROL → (nghe tiếng ồn) STALK → POUNCE → RECOVER → PATROL; dây chun → DISTRACTED.
-- Toạ độ dùng điểm chân mèo (feet). Server đổi sang CFrame của Model.

export type Vec3 = { x: number, y: number, z: number }
export type CatState = "PATROL" | "STALK" | "POUNCE" | "RECOVER" | "DISTRACTED"

export type Zone = {
	cx: number,
	cz: number,
	hx: number,
	hz: number,
	floorY: number,
}

export type Params = {
	hearThreshold: number,
	hearRadius: number,
	stalkSec: number,
	stalkSpeed: number,
	pounceRange: number,
	pounceTime: number,
	pounceHeight: number,
	recoverSec: number,
	patrolSpeed: number,
	walkSpeed: number,
	chaseSpeed: number,
}

export type NoiseEvent = {
	x: number,
	y: number,
	z: number,
	loudness: number,
	sourceId: number,
}

export type Brain = {
	state: CatState,
	timer: number,
	phase: number,
	pos: Vec3,
	yaw: number,
	target: Vec3,
	targetId: number,
	from: Vec3,
	distractSec: number,
	zone: Zone,
	params: Params,
	clock: number,
}

export type Pose = {
	x: number,
	y: number,
	z: number,
	yaw: number,
	crouch: number,
	pitch: number,
	tail: number,
	alert: boolean,
}

export type StepEvent = {
	kind: "pounce_start" | "pounce_land" | "recovered" | "distract_end",
	x: number,
	y: number,
	z: number,
	targetId: number,
}

local CatBrain = {}

local function v(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

local function dist2(a: Vec3, b: Vec3): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function patrolPoint(zone: Zone, phase: number): Vec3
	return v(zone.cx + math.sin(phase) * zone.hx * 0.85, zone.floorY, zone.cz + math.cos(phase) * zone.hz * 0.85)
end

local function faceToward(b: Brain, tx: number, tz: number)
	local dx, dz = tx - b.pos.x, tz - b.pos.z
	if dx * dx + dz * dz > 0.01 then
		b.yaw = math.atan2(-dx, -dz)
	end
end

-- Đi về phía (tx, tz) tối đa `speed * dt`; trả về true nếu đã tới
local function moveToward(b: Brain, tx: number, tz: number, speed: number, dt: number): boolean
	local dx, dz = tx - b.pos.x, tz - b.pos.z
	local d = math.sqrt(dx * dx + dz * dz)
	faceToward(b, tx, tz)
	local stepLen = speed * dt
	if d <= stepLen or d < 0.05 then
		b.pos = v(tx, b.zone.floorY, tz)
		return true
	end
	b.pos = v(b.pos.x + dx / d * stepLen, b.zone.floorY, b.pos.z + dz / d * stepLen)
	return false
end

function CatBrain.new(zone: Zone, params: Params): Brain
	local start = patrolPoint(zone, 0)
	return {
		state = "PATROL",
		timer = 0,
		phase = 0,
		pos = start,
		yaw = 0,
		target = start,
		targetId = 0,
		from = start,
		distractSec = 0,
		zone = zone,
		params = params,
		clock = 0,
	}
end

-- Đổi phòng: dịch mèo sang vùng tuần tra mới (dịch chuyển hợp lệ do server)
function CatBrain.setZone(b: Brain, zone: Zone)
	b.zone = zone
	b.state = "PATROL"
	b.timer = 0
	b.phase = 0
	b.pos = patrolPoint(zone, 0)
	b.distractSec = 0
	b.targetId = 0
end

-- Mức nghe thấy của một tiếng ồn (0..1+) tại vị trí mèo
function CatBrain.perceived(b: Brain, n: NoiseEvent): number
	local d = math.sqrt((n.x - b.pos.x) ^ 2 + (n.y - b.pos.y) ^ 2 * 0.25 + (n.z - b.pos.z) ^ 2)
	local falloff = math.max(0, 1 - d / b.params.hearRadius)
	return math.max(0, n.loudness) * falloff
end

-- Trả về true nếu tiếng ồn khiến mèo chuyển sang rình
function CatBrain.hear(b: Brain, n: NoiseEvent): boolean
	-- đang vồ / mải chơi / liếm lông sau cú vồ thì không nghe (cho người chơi thời gian chạy)
	if b.state == "POUNCE" or b.state == "DISTRACTED" or b.state == "RECOVER" then
		return false
	end
	local p = CatBrain.perceived(b, n)
	if p < b.params.hearThreshold then
		return false
	end
	if b.state == "STALK" then
		-- tiếng to hơn thì đổi mục tiêu, không reset thời gian rình
		b.target = v(n.x, n.y, n.z)
		b.targetId = n.sourceId
		return false
	end
	b.state = "STALK"
	b.timer = 0
	b.target = v(n.x, n.y, n.z)
	b.targetId = n.sourceId
	return true
end

function CatBrain.distract(b: Brain, point: Vec3, seconds: number)
	b.state = "DISTRACTED"
	b.timer = 0
	b.distractSec = math.max(b.distractSec, seconds)
	b.target = v(point.x, b.zone.floorY, point.z)
	b.targetId = 0
end

-- Một nhịp mô phỏng. `track` = vị trí hiện tại của người bị rình (nil nếu đã rời/biến mất).
function CatBrain.step(b: Brain, dt: number, track: Vec3?): { StepEvent }
	local events: { StepEvent } = {}
	local p = b.params
	b.clock += dt
	b.timer += dt
	if b.state == "PATROL" then
		b.phase += p.patrolSpeed * dt
		local goal = patrolPoint(b.zone, b.phase)
		moveToward(b, goal.x, goal.z, p.walkSpeed, dt)
	elseif b.state == "STALK" then
		if track then
			b.target = v(track.x, track.y, track.z)
		end
		moveToward(b, b.target.x, b.target.z, p.stalkSpeed, dt)
		if dist2(b.pos, b.target) <= p.pounceRange or b.timer >= p.stalkSec then
			b.state = "POUNCE"
			b.timer = 0
			b.from = v(b.pos.x, b.pos.y, b.pos.z)
			faceToward(b, b.target.x, b.target.z)
			table.insert(events, { kind = "pounce_start", x = b.target.x, y = b.target.y, z = b.target.z, targetId = b.targetId } :: StepEvent)
		end
	elseif b.state == "POUNCE" then
		local u = math.clamp(b.timer / p.pounceTime, 0, 1)
		local landY = math.max(b.zone.floorY, b.target.y - 1.5)
		local baseY = b.from.y + (landY - b.from.y) * u
		b.pos = v(b.from.x + (b.target.x - b.from.x) * u, baseY + 4 * p.pounceHeight * u * (1 - u), b.from.z + (b.target.z - b.from.z) * u)
		if u >= 1 then
			b.state = "RECOVER"
			b.timer = 0
			table.insert(events, { kind = "pounce_land", x = b.pos.x, y = b.pos.y, z = b.pos.z, targetId = b.targetId } :: StepEvent)
		end
	elseif b.state == "RECOVER" then
		-- rơi dần về mặt sàn nếu vồ lên chỗ cao
		if b.pos.y > b.zone.floorY then
			b.pos = v(b.pos.x, math.max(b.zone.floorY, b.pos.y - 60 * dt), b.pos.z)
		end
		if b.timer >= p.recoverSec then
			b.state = "PATROL"
			b.timer = 0
			b.targetId = 0
			b.phase = math.atan2(b.pos.x - b.zone.cx, b.pos.z - b.zone.cz)
			table.insert(events, { kind = "recovered", x = b.pos.x, y = b.pos.y, z = b.pos.z, targetId = 0 } :: StepEvent)
		end
	elseif b.state == "DISTRACTED" then
		b.distractSec = math.max(0, b.distractSec - dt)
		if b.pos.y > b.zone.floorY then
			b.pos = v(b.pos.x, math.max(b.zone.floorY, b.pos.y - 60 * dt), b.pos.z)
		end
		local arrived = moveToward(b, b.target.x, b.target.z, p.chaseSpeed, dt)
		if arrived then
			b.yaw += math.sin(b.clock * 9) * 0.08 -- vờn dây chun
		end
		if b.distractSec <= 0 then
			b.state = "PATROL"
			b.timer = 0
			b.phase = math.atan2(b.pos.x - b.zone.cx, b.pos.z - b.zone.cz)
			table.insert(events, { kind = "distract_end", x = b.pos.x, y = b.pos.y, z = b.pos.z, targetId = 0 } :: StepEvent)
		end
	end
	return events
end

function CatBrain.pose(b: Brain): Pose
	local crouch, pitch = 0, 0
	if b.state == "STALK" then
		crouch, pitch = 1, -0.12
	elseif b.state == "POUNCE" then
		local u = math.clamp(b.timer / b.params.pounceTime, 0, 1)
		pitch = 0.35 - u * 0.7
	elseif b.state == "RECOVER" then
		pitch = 0.18
	end
	local tailSpeed = if b.state == "STALK" then 9 elseif b.state == "DISTRACTED" then 6 else 2.2
	return {
		x = b.pos.x,
		y = b.pos.y,
		z = b.pos.z,
		yaw = b.yaw,
		crouch = crouch,
		pitch = pitch,
		tail = math.sin(b.clock * tailSpeed) * (if b.state == "STALK" then 0.25 else 0.5),
		alert = b.state == "STALK" or b.state == "POUNCE",
	}
end

return CatBrain
