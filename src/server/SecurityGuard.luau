--!strict
-- src/server/SecurityGuard.luau
-- Chống Exploit & Rate-Limit trượt cho Game 13: Micro-World: Toy Room

local SecurityGuard = {}
local lastAt: { [string]: number } = {}
local logWin: { [string]: { number } } = {}

function SecurityGuard.isSafeShortString(val: unknown, maxLen: number): boolean
	if type(val) ~= "string" then
		return false
	end
	local s = val :: string
	return #s > 0 and #s <= maxLen
end

function SecurityGuard.checkRateLimit(plr: Player, ch: string, minCd: number, maxPerSec: number): boolean
	local now = os.clock()
	local key = tostring(plr.UserId) .. ":" .. ch
	local prev = lastAt[key]
	if prev and (now - prev) < minCd then
		return false
	end
	local log = logWin[key]
	if not log then
		log = {}
		logWin[key] = log
	end
	local wp = 1
	for rp = 1, #log do
		if (now - log[rp]) < 1.0 then
			log[wp] = log[rp]
			wp += 1
		end
	end
	for cp = #log, wp, -1 do
		log[cp] = nil
	end
	if #log >= maxPerSec then
		return false
	end
	table.insert(log, now)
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
