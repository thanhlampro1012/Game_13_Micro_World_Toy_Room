--!strict
-- src/server/GrappleMath.luau
-- Pha 1.1 · Toán móc kẹp giấy (logic THUẦN): chọn móc tốt nhất & vận tốc bay theo quỹ đạo parabol.

export type Vec3 = { x: number, y: number, z: number }

local GrappleMath = {}

local MIN_DIST = 4

-- Chọn móc trong tầm, ưu tiên móc CAO hơn người chơi (leo sàn → bàn → bậu cửa sổ).
-- Trả về chỉ số móc hoặc nil.
function GrappleMath.chooseAnchor(pos: Vec3, anchors: { Vec3 }, maxRange: number): number?
	local best: number? = nil
	local bestScore = -math.huge
	for i, a in ipairs(anchors) do
		local d = math.sqrt((a.x - pos.x) ^ 2 + (a.y - pos.y) ^ 2 + (a.z - pos.z) ^ 2)
		if d <= maxRange and d > MIN_DIST then
			local heightBonus = math.max(0, a.y - pos.y) * 1.6
			local score = heightBonus - d * 0.45
			if score > bestScore then
				bestScore = score
				best = i
			end
		end
	end
	return best
end

-- Vận tốc ban đầu để bay từ `from` tới điểm cao hơn móc `overshoot` stud trong thời gian T (giây)
function GrappleMath.launchVelocity(from: Vec3, to: Vec3, gravity: number, overshoot: number): (Vec3, number)
	local dx, dy, dz = to.x - from.x, (to.y + overshoot) - from.y, to.z - from.z
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	local t = math.clamp(dist / 75, 0.45, 1.05)
	return { x = dx / t, y = dy / t + 0.5 * gravity * t, z = dz / t }, t
end

-- Vị trí theo thời gian (dùng cho test & vẽ dây)
function GrappleMath.positionAt(from: Vec3, vel: Vec3, gravity: number, t: number): Vec3
	return { x = from.x + vel.x * t, y = from.y + vel.y * t - 0.5 * gravity * t * t, z = from.z + vel.z * t }
end

return GrappleMath
