--!strict
-- src/server/MovementValidator.luau
-- Pha 5.1 · Chống hack dịch chuyển (logic THUẦN → fuzz-test bằng `luau`).
-- Server lấy mẫu vị trí nhân vật ~10 lần/giây. Nếu quãng đường vượt giới hạn vật lý
-- (đi bộ / nhảy / rơi / lực đẩy do server cấp) thì khoá tương tác (nhặt, lắp, móc) và kéo về vị trí hợp lệ.

export type Params = {
	maxSpeed: number,
	fallSpeed: number,
	tolerance: number,
	lockSec: number,
	snapbackDist: number,
}

export type State = {
	x: number,
	y: number,
	z: number,
	t: number,
	allowUntil: number,
	allowSpeed: number,
	lockedUntil: number,
	strikes: number,
	lastStrikeAt: number,
	ready: boolean,
}

export type Verdict = "ok" | "violation" | "snapback"

local MovementValidator = {}

local JUMP_UP_SPEED = 60

function MovementValidator.new(): State
	return { x = 0, y = 0, z = 0, t = 0, allowUntil = 0, allowSpeed = 0, lockedUntil = 0, strikes = 0, lastStrikeAt = -math.huge, ready = false }
end

-- Dịch chuyển do SERVER thực hiện (hồi sinh, đổi phòng): đặt lại mốc
function MovementValidator.reset(s: State, x: number, y: number, z: number, t: number)
	s.x, s.y, s.z, s.t = x, y, z, t
	s.ready = true
end

-- Server vừa đẩy nhân vật (móc kẹp, gối nảy, mèo hất...): nới giới hạn tốc độ trong `seconds`
function MovementValidator.allow(s: State, t: number, seconds: number, speed: number)
	if t > s.allowUntil then
		s.allowSpeed = 0 -- lần nới trước đã hết hạn
	end
	s.allowSpeed = math.max(s.allowSpeed, speed)
	s.allowUntil = math.max(s.allowUntil, t + seconds)
end

function MovementValidator.canInteract(s: State, t: number): boolean
	return t >= s.lockedUntil
end

-- Trả về "ok" | "violation" (khoá tương tác, chấp nhận vị trí) | "snapback" (giữ vị trí cũ, server kéo về)
function MovementValidator.sample(s: State, p: Params, x: number, y: number, z: number, t: number): Verdict
	if not s.ready then
		MovementValidator.reset(s, x, y, z, t)
		return "ok"
	end
	local dt = math.max(1e-3, t - s.t)
	-- giảm dần số lần vi phạm khi chơi sạch 10 giây
	if s.strikes > 0 and t - s.lastStrikeAt > 10 then
		s.strikes -= 1
		s.lastStrikeAt = t
	end
	local bonus = if t <= s.allowUntil then s.allowSpeed else 0
	local dx, dy, dz = x - s.x, y - s.y, z - s.z
	local horiz = math.sqrt(dx * dx + dz * dz)
	local up = math.max(0, dy)
	local down = math.max(0, -dy)
	local limH = (p.maxSpeed + bonus) * dt + p.tolerance
	local limUp = (JUMP_UP_SPEED + bonus) * dt + p.tolerance
	local limDown = (p.fallSpeed + bonus) * dt + p.tolerance
	local excess = math.max(horiz - limH, up - limUp, down - limDown)
	if excess <= 0 then
		s.x, s.y, s.z, s.t = x, y, z, t
		return "ok"
	end
	s.strikes += 1
	s.lastStrikeAt = t
	s.lockedUntil = t + p.lockSec
	if excess >= p.snapbackDist then
		s.t = t -- giữ vị trí hợp lệ cũ
		return "snapback"
	end
	s.x, s.y, s.z, s.t = x, y, z, t
	return "violation"
end

return MovementValidator
