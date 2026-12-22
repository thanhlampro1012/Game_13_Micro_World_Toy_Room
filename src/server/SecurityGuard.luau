--!strict
-- src/server/SecurityGuard.luau
-- Chống Exploit & Rate-Limit trượt cho Game 13: Micro-World: Toy Room

local SecurityGuard = {}
local lastAt: { [string]: number } = {}
local logWin: { [string]: { number } } = {}
local clock: () -> number = os.clock

-- Chỉ dùng trong tests/run.luau để giả lập thời gian
function SecurityGuard.setClockForTests(fn: () -> number)
	clock = fn
end

function SecurityGuard.isSafeShortString(val: unknown, maxLen: number): boolean
	if type(val) ~= "string" then
		return false
	end
	local s = val :: string
	return #s > 0 and #s <= maxLen and string.find(s, "[%c]") == nil
end

-- Cho phép tối đa `maxPerSec` lần/giây và cách nhau ít nhất `minCd` giây cho mỗi kênh của mỗi người chơi
function SecurityGuard.checkRateLimit(plr: Player, ch: string, minCd: number, maxPerSec: number): boolean
	local now = clock()
	local key = tostring(plr.UserId) .. ":" .. ch
	local prev = lastAt[key]
	if prev and (now - prev) < minCd then
		return false
	end
	local kept: { number } = {}
	for _, ts in ipairs(logWin[key] or {}) do
		if (now - ts) < 1.0 then
			table.insert(kept, ts)
		end
	end
	if #kept >= maxPerSec then
		logWin[key] = kept
		return false
	end
	table.insert(kept, now)
	logWin[key] = kept
	lastAt[key] = now
	return true
end

function SecurityGuard.cleanupPlayer(userId: number)
	local prefix = tostring(userId) .. ":"
	for k in pairs(lastAt) do
		if string.sub(k, 1, #prefix) == prefix then
			lastAt[k] = nil
		end
	end
	for k in pairs(logWin) do
		if string.sub(k, 1, #prefix) == prefix then
			logWin[k] = nil
		end
	end
end

return SecurityGuard
