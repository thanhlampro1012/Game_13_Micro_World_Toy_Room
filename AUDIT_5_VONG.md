# Nhật ký 5 vòng: kiểm thử → sửa → đề xuất → nâng cấp

Ngày: 2026-12-22 · Phạm vi: toàn bộ `src/`, `tools/`, `tests/` sau khi làm xong 12 Master Prompt (Pha 0–5).

## Điểm xuất phát (Pha 0.1–0.2)
- `verify_project.py` gốc: 10/10 PASS nhưng chỉ dò chuỗi bằng regex.
- Type check thật (`luau-lsp analyze --platform=roblox`): **35 lỗi** strict.
- Kiểm tra hình học map: cầu thang sách chui **dưới** mặt bàn (bậc 5 cao 22, đáy bàn 23), Máy Phóng To lún 1.5 stud vào bậu cửa, `PaperclipAnchor_6` nằm **trong** máy.
- Lỗi dữ liệu: GetAsync lỗi → hồ sơ mặc định ghi đè dữ liệu thật khi lưu; biên nhận DevProduct chỉ nằm trong RAM; VIP pass không có tác dụng; toast chỉ có tiếng Anh.

## Vòng 1 — Rà logic gameplay + song ngữ
- **Kiểm thử:** đọc lại toàn bộ `ToyRoomSurvivalService` (chưa có Studio để chạy).
- **Lỗi tìm thấy:** banner "vào phòng", hiệu ứng đổi phòng và thông báo thành tựu dùng tên tiếng Anh cho cả bản VI; thành tựu hiện 2 toast đè nhau; toast mua hàng chỉ có tên EN.
- **Sửa:** banner lưu dạng hàm theo ngôn ngữ; `fxText` gửi riêng chữ EN/VI; bỏ toast trùng; thêm hook `langOf` cho MonetizationService.
- **Đề xuất → nâng cấp:** mèo vừa vồ xong (RECOVER) thì **không nghe** để người chơi kịp chạy; cảnh báo song ngữ ngay trước cú vồ. Có test.

## Vòng 2 — An toàn dữ liệu & hiệu năng server
- **Lỗi tìm thấy:** `DataProfileService.get()` tự gọi DataStore khi hồ sơ chưa có → nhân vật spawn trước khi tải xong sẽ **tải đôi** (lần sau có thể ghi đè lần trước); người đã thoát vẫn bị tạo lại hồ sơ (rò bộ nhớ).
- **Sửa:** `get()` không bao giờ gọi DataStore, trả hồ sơ tạm không lưu; `touch()` bỏ qua hồ sơ tạm.
- **Nâng cấp:** báo song ngữ "tạm thời không lưu được" khi DataStore lỗi (trung thực với người chơi); cache vùng gameplay và model máy dọn dẹp (bỏ cấp phát bảng + `FindFirstChild` mỗi frame).

## Vòng 3 — Bảo mật tham số remote (Pha 5.1)
- **Kiểm thử mới:** fuzz 5000 chuỗi byte ngẫu nhiên + 14 giá trị xấu (nil, bảng, số, chuỗi rỗng, 33 ký tự, ký tự điều khiển, mã ANSI) qua `isSafeShortString`; giả lập 20 giây spam remote qua `checkRateLimit` với đồng hồ giả.
- **Kết quả:** không lọt giá trị xấu; không bao giờ vượt `minCd` hay số lần/giây; `cleanupPlayer` xoá sạch trạng thái.
- **Nâng cấp:** `SecurityGuard.setClockForTests` để test thời gian chính xác.

## Vòng 4 — HUD điện thoại (Pha 4.1)
- **Kiểm thử mới:** 9 cỡ màn × cảm ứng/chuột × thanh Roblox 36/58px: không tràn, modal nằm dưới thanh trên và cao ≥ 200px, 3 nút không đè HUD cố định, cần điều khiển, nút nhảy.
- **Lỗi tìm thấy:** ở màn ≤ 392px, dòng trạng thái quá dài nên chữ bị thu tới cỡ tối thiểu.
- **Sửa:** chế độ chữ gọn khi màn hẹp (bỏ tên phòng/tên máy), chữ đỏ khi máy dọn dẹp đang bật.

## Vòng 5 — Cân bằng độ công bằng
- **Kiểm thử mới:** khoảng chạy được trong thời gian vồ với độ trễ phản xạ 0.1–0.35s.
- **Lỗi tìm thấy:** vồ 0.75s, bán kính 9.5 → trễ 0.25s chỉ chạy được 9.0 stud: **không thể né**.
- **Sửa:** `CAT_POUNCE_TIME` 0.9s, `CAT_POUNCE_RADIUS` 9.0 → trễ 0.35s vẫn chạy được 9.9 stud. Có test khoá lại.

## Bổ sung (rà chéo khi làm Game 14)
- **Lỗi tìm thấy:** toast "Đã nâng … lên Lv.x" và "Đã mở khoá …" hiện ID thô (`long_clip`, `golden_clip`) thay vì tên.
- **Sửa:** `ActionResult` mang thêm `nameEn/nameVi`; `ToyRoomSurvivalService.notifyResult` chèn tên đúng ngôn ngữ làm tham số `{1}`.

## Kết quả cuối
```
python -X utf8 tools/verify_project.py   (có LUAU_BIN, LUAU_LSP_BIN, LUAU_DEFS)
[PASS] 1/13 … [PASS] 13/13
Luau tests: 24 passed, 0 failed · luau-lsp: 0 lỗi (gốc 35) · Selene 0/0 · Map checks ALL PASS · Rojo build OK
```

## Chưa xác minh (cần chủ game)
- Chạy thật trong Roblox Studio: vật lý đẩy `ApplyImpulse`, tween phím đàn, âm thanh `rbxasset://sounds/*`, hiển thị HUD trên điện thoại thật.
- GamePass/DevProduct/Badge ID thật và DataStore trên server live (Pha 5.2).

## Đề xuất cho bản sau
- Phòng thứ 3 "Phòng Tắm" (bồn rửa trơn, vòi nước chảy) dùng lại `map_data.py`.
- Bảng xếp hạng thời gian thoát phòng (OrderedDataStore).
- Chế độ "Mèo ngủ" cho người mới (tắt vồ 2 phút đầu).
