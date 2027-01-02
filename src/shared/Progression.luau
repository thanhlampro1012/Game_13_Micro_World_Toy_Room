--!strict
-- src/shared/Progression.luau
-- Công thức tiến trình (logic THUẦN, dùng chung client/server, có unit test):
-- giá nâng cấp, chỉ số theo cấp, chuỗi điểm danh, nhiệm vụ ngày, mở khoá thành tựu.

local Progression = {}

export type CostSpec = { baseCost: number, stepCost: number, maxLevel: number }
export type StatGoal = { id: string, stat: string, goal: number }

-- Giá nâng cấp từ level → level+1, nil nếu đã tối đa
function Progression.upgradeCost(spec: CostSpec, level: number): number?
	if level >= spec.maxLevel then
		return nil
	end
	return spec.baseCost + math.max(0, level) * spec.stepCost
end

function Progression.grappleRange(base: number, perLevel: number, level: number): number
	return base + math.clamp(level, 0, 5) * perLevel
end

function Progression.grappleCooldown(base: number, minCd: number, level: number): number
	return math.max(minCd, base - math.clamp(level, 0, 5) * 0.18)
end

function Progression.bandCooldown(base: number, minCd: number, level: number): number
	return math.max(minCd, base - math.clamp(level, 0, 5) * 0.25)
end

function Progression.distractSeconds(base: number, bellLevel: number): number
	return base + math.clamp(bellLevel, 0, 5) * 1.2
end

function Progression.vacuumPull(base: number, perGrip: number, minPull: number, gripLevel: number): number
	return math.max(minPull, base - math.clamp(gripLevel, 0, 5) * perGrip)
end

-- Đế nỉ: mỗi cấp giảm 12% tiếng ồn bước chân/tiếp đất (tối thiểu 40%)
function Progression.noiseMultiplier(softLevel: number): number
	return math.max(0.4, 1 - math.clamp(softLevel, 0, 5) * 0.12)
end

-- Chuỗi điểm danh: trả về (streak mới, có nhận được không)
function Progression.nextStreak(lastDay: number, today: number, streak: number, cycle: number): (number, boolean)
	if lastDay == today then
		return streak, false
	end
	if lastDay == today - 1 then
		return (streak % cycle) + 1, true
	end
	return 1, true
end

-- Những thành tựu vừa đạt (chưa có trong `owned`)
function Progression.newAchievements(stats: { [string]: number }, list: { StatGoal }, owned: { [string]: boolean }): { string }
	local out: { string } = {}
	for _, a in ipairs(list) do
		if not owned[a.id] and (stats[a.stat] or 0) >= a.goal then
			table.insert(out, a.id)
		end
	end
	return out
end

-- Tiến độ nhiệm vụ ngày = chỉ số hôm nay (kẹp trong [0, goal])
function Progression.questProgress(dayStats: { [string]: number }, stat: string, goal: number): number
	return math.clamp(math.floor(dayStats[stat] or 0), 0, goal)
end

-- Thưởng Bạn Bè cùng server: +10% mỗi bạn, tối đa +30% Xu Nút Áo
function Progression.friendBonusPct(friendCount: number): number
	return math.clamp(math.floor(friendCount), 0, 3) * 10
end

function Progression.friendCoinMultiplier(friendCount: number): number
	return 1 + Progression.friendBonusPct(friendCount) / 100
end

-- 3 Mức Đồ Họa: 1 (Low), 2 (Medium), 3 (High)
function Progression.clampGraphicsQuality(level: number): number
	return math.clamp(math.floor(level), 1, 3)
end

-- Định dạng kỷ lục thời gian thoát hiểm (mm:ss.t)
function Progression.formatEscapeTime(seconds: number): string
	if seconds <= 0 or seconds ~= seconds then
		return "--:--"
	end
	local tenths = math.floor(seconds * 10 + 0.5)
	local mins = math.floor(tenths / 600)
	local remTenths = tenths % 600
	local secs = math.floor(remTenths / 10)
	local t = remTenths % 10
	return string.format("%02d:%02d.%d", mins, secs, t)
end

return Progression
