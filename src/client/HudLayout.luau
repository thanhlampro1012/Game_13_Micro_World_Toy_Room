--!strict
-- src/client/HudLayout.luau
-- Pha 4.1 · Bố cục HUD theo kích thước màn hình (logic THUẦN → unit test các cỡ 320–1920px).
-- Điện thoại (cảm ứng): 3 nút [E]/[F]/[R] xếp dọc bên phải, PHÍA TRÊN nút nhảy mặc định của Roblox,
-- không đè cần điều khiển ảo bên trái. Máy tính: thanh dock giữa đáy màn hình.

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	touch: boolean,
	narrow: boolean,
	topBar: Rect,
	topRows: number,
	statusRect: Rect,
	coinsRect: Rect,
	topButtons: { Rect },
	noiseRect: Rect,
	catRect: Rect,
	banner: Rect,
	toast: Rect,
	actions: { Rect },
	modal: Rect,
	reserved: { Rect },
	minTap: number,
}

local HudLayout = {}

local MARGIN = 8
HudLayout.MIN_TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = math.floor(x + 0.5), y = math.floor(y + 0.5), w = math.floor(w + 0.5), h = math.floor(h + 0.5) }
end

-- Vùng điều khiển mặc định của Roblox trên điện thoại (cần ảo trái + nút nhảy phải)
function HudLayout.reservedTouchZones(vw: number, vh: number): { Rect }
	local small = math.min(vw, vh) <= 500
	local thumbW = math.min(vw * 0.45, 260)
	local thumbH = math.min(vh * 0.5, 260)
	local jump = if small then 100 else 180
	local jumpH = if small then 100 else 220
	return {
		rect(0, vh - thumbH, thumbW, thumbH),
		rect(vw - jump, vh - jumpH, jump, jumpH),
	}
end

function HudLayout.compute(vw: number, vh: number, touch: boolean, insetTop: number): Layout
	local narrow = vw < 560
	local top = insetTop + MARGIN
	local barW = math.min(vw - MARGIN * 2, 820)
	local barX = (vw - barW) / 2
	local rowH = if narrow then 40 else 48
	local rows = if narrow then 2 else 1
	local barH = rowH * rows + (if narrow then 6 else 0)
	local topBar = rect(barX, top, barW, barH)

	-- 4 nút trên thanh: ngôn ngữ, âm, trợ giúp, cửa hàng (mỗi nút ≥ 44px)
	local btnH = math.max(HudLayout.MIN_TAP, rowH - 4)
	local shopW = math.max(84, math.min(120, barW * 0.2))
	local smallW = HudLayout.MIN_TAP + 4
	local buttonsW = smallW * 3 + shopW + 3 * 6
	local topButtons: { Rect } = {}
	local statusRect: Rect
	local coinsRect: Rect
	if narrow then
		statusRect = rect(8, 2, barW * 0.55 - 8, rowH - 4)
		coinsRect = rect(barW * 0.55, 2, barW * 0.45 - 8, rowH - 4)
		local bx = barW - 8 - buttonsW
		local by = rowH + 2
		for i = 1, 3 do
			table.insert(topButtons, rect(bx + (i - 1) * (smallW + 6), by, smallW, btnH))
		end
		table.insert(topButtons, rect(bx + 3 * (smallW + 6), by, shopW, btnH))
	else
		local textW = barW - buttonsW - 24
		statusRect = rect(10, 2, textW * 0.56, rowH - 4)
		coinsRect = rect(10 + textW * 0.56, 2, textW * 0.44, rowH - 4)
		local bx = barW - 8 - buttonsW
		for i = 1, 3 do
			table.insert(topButtons, rect(bx + (i - 1) * (smallW + 6), 2, smallW, btnH))
		end
		table.insert(topButtons, rect(bx + 3 * (smallW + 6), 2, shopW, btnH))
	end

	local y = top + barH + 6
	local meterW = math.min(220, vw * 0.42)
	local noiseRect = rect(barX, y, meterW, 18)
	local catRect = rect(barX + meterW + 8, y - 2, math.max(80, barW - meterW - 8), 22)
	y += 26
	local bannerW = math.min(vw - MARGIN * 2, 640)
	local banner = rect((vw - bannerW) / 2, y, bannerW, 30)
	y += 36
	local toastW = math.min(vw - MARGIN * 2, 480)
	local toast = rect((vw - toastW) / 2, y, toastW, 30)
	local hudBottom = y + 30

	local actions: { Rect } = {}
	local reserved: { Rect } = {}
	if touch then
		reserved = HudLayout.reservedTouchZones(vw, vh)
		local jumpZone = reserved[2]
		local s = math.clamp(math.min(vw, vh) * 0.16, 54, 76)
		local gap = 10
		local x = vw - s - 16
		local bottom = jumpZone.y - 12
		-- nếu cột 3 nút đụng HUD phía trên (màn ngang thấp) thì xếp thành hàng ngang trên nút nhảy
		if bottom - 3 * s - 2 * gap < hudBottom + 6 then
			local rowY = jumpZone.y - s - 12
			for i = 1, 3 do
				table.insert(actions, rect(vw - 16 - i * s - (i - 1) * gap, rowY, s, s))
			end
		else
			for i = 1, 3 do
				table.insert(actions, rect(x, bottom - i * s - (i - 1) * gap, s, s))
			end
		end
	else
		local w = math.min(190, (vw - 48) / 3)
		local total = w * 3 + 16
		local x0 = (vw - total) / 2
		for i = 1, 3 do
			table.insert(actions, rect(x0 + (i - 1) * (w + 8), vh - 64, w, 50))
		end
	end

	local modalW = math.min(vw - 24, 460)
	local modalTop = top + barH + 8
	local modalH = math.min(vh - modalTop - 16, 440)
	local modal = rect((vw - modalW) / 2, modalTop, modalW, modalH)

	return {
		touch = touch,
		narrow = narrow,
		topBar = topBar,
		topRows = rows,
		statusRect = statusRect,
		coinsRect = coinsRect,
		topButtons = topButtons,
		noiseRect = noiseRect,
		catRect = catRect,
		banner = banner,
		toast = toast,
		actions = actions,
		modal = modal,
		reserved = reserved,
		minTap = HudLayout.MIN_TAP,
	}
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

return HudLayout
