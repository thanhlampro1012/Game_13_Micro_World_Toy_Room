# GDD CHI TIẾT — Game 13: Micro-World: Toy Room

## 1. Tổng quan
- **Thể loại:** Bright Scale Co-op Survival / Extraction · 1–4 người, chơi solo được ngay.
- **Vòng chơi (3–5 phút/phòng):** vào phòng → tìm 4 linh kiện phát sáng → né Mèo Boss & máy dọn dẹp → lắp vào Máy Phóng To → cả đội nhận Xu → sang phòng tiếp theo.
- **Tỉ lệ:** nhân vật `ScaleTo(0.55)`, đồ vật to gấp nhiều lần (bàn cao 26 stud, bậu cửa 42 stud).

## 2. Phòng
| Phòng | Leo lên bằng | Nguy hiểm riêng | Linh kiện |
|---|---|---|---|
| Phòng Ngủ | Chồng sách (5 bậc), móc kẹp giấy, gối nảy, bàn phím lò xo | Máy Hút Bụi | Pin AA, Cúc Đồng, Cuộn Dây Đồng, Bi Lăng Kính |
| Nhà Bếp | Hộp ngũ cốc (5 bậc), máy nướng bánh nảy, móc trên kệ | Robot Lau Nhà, bếp nóng 5s/7s | Bánh Răng, Nam Châm, Bóng Đèn Mini, Lò Xo Bút |

## 3. Cơ chế
- **Móc kẹp giấy `[E]`:** chọn kẹp gần nhất trong tầm 68 (+14/cấp), ưu tiên kẹp cao; bay theo quỹ đạo tính sẵn, có dây Beam căng dần. Hồi chiêu 2.0s → 0.8s.
- **Ná dây chun `[F]`:** dây chun bay ra trước mặt, Mèo chạy theo 7s (+ Chuông Dụ Mèo).
- **Mèo Boss:** `PATROL → STALK (≤2.4s) → POUNCE (0.9s, bán kính 9, sát thương 25 — luôn né được nếu phản xạ ≤ 0.35s) → RECOVER (2.2s, không nghe) → PATROL`; `DISTRACTED` khi bị dụ. Mắt chuyển đỏ khi rình. Người bị nhắm nhận cảnh báo trước cú vồ.
- **Tiếng ồn:** tiếp đất mạnh 0.6, phím đàn 0.9, móc 0.35, nhặt 0.3; giảm 0.45/giây. Đế Nỉ Êm Chân giảm 12%/cấp tiếng tiếp đất.
- **Máy dọn dẹp:** mỗi 24s bật 9s, hút người trong bán kính 28 ở dưới sàn; chạm lõi mất 20 HP. Giày Bám Thảm giảm lực hút.
- **Nhiệm vụ phụ:** Nút Áo Vàng (+15 Xu), trượt thước kẻ < 4s (+40 Xu).

## 4. Kinh tế
- Linh kiện +80 Xu (người nhặt), thoát phòng +320 Xu (cả đội). Xu chơi game nhân với Pass x2 Xu / VIP (+25%).
- Nâng cấp 5 cấp: Dây Kẹp Giấy Dài, Ná Siêu Đàn Hồi, Chuông Dụ Mèo, Giày Bám Thảm, Đế Nỉ Êm Chân.
- Quà ngày 7 bậc (90 → 780 Xu), 3 nhiệm vụ ngày (300/250/200 Xu), mã quà `TINYROOM13` +250, `PAPERCLIP` +300, `MEOWBOSS` +350.
- Skin: Kẹp Giấy Vàng (1500 Xu hoặc GamePass), Kẹp Giấy Cầu Vồng 2400, Balo Nút Áo 900, Balo Đê Khâu 1800.
- Robux (chỉ khi đã điền ID thật): VIP 149, x2 Xu 199, Kẹp Vàng 99; +550 Xu 49, +2.200 Xu 149, Đèn Laser Dụ Mèo 29.

## 5. Thành tựu (BadgeService)
Thoát Hiểm Đầu Tiên · Chuyên Gia Thoát Phòng (10) · Sống Sót Nhà Bếp · Nghệ Sĩ Bàn Phím (60 phím) · Người Thuần Mèo (25 lần dụ) · Vua Nút Áo (100) · Tay Trượt Thước Kẻ (20).

## 6. HUD & thiết bị
- PC: thanh trên + dock 3 nút ở đáy. Điện thoại: 3 nút lớn ≥ 54px xếp dọc phía trên nút nhảy, không đè cần điều khiển. Màn ≤ 560px: thanh trên 2 hàng, chữ trạng thái rút gọn.
- Tự nhận ngôn ngữ theo `LocaleId`, nút EN/VI đổi ngay. Tay cầm: X/Y/R1, Select mở cửa hàng.
