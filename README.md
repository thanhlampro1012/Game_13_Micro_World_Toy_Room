# Micro-World: Toy Room · Thu Nhỏ 2cm Sinh Tồn

<p align="center">
  <img src="assets/thumbnail_main_16x9.png" alt="Micro-World: Toy Room Cover" width="100%" />
</p>

## 🎨 Bộ Ảnh Bìa & Biểu Tượng Roblox (`assets/`)

| Tệp ảnh | Kích thước | Công dụng trên Roblox | Xem trước |
| :--- | :---: | :--- | :---: |
| [`assets/game_icon_1x1.png`](assets/game_icon_1x1.png) | `1024 × 1024 (1:1)` | Game Icon (PC & Mobile) | <img src="assets/game_icon_1x1.png" alt="Micro-World: Toy Room" width="130" /> |
| [`assets/thumbnail_main_16x9.png`](assets/thumbnail_main_16x9.png) | `1920 × 1080 (16:9)` | Thumbnail #1 (Ảnh bìa chính) | <img src="assets/thumbnail_main_16x9.png" alt="Micro-World: Toy Room" width="230" /> |
| [`assets/thumbnail_kitchen_16x9.png`](assets/thumbnail_kitchen_16x9.png) | `1920 × 1080 (16:9)` | Thumbnail #2 (Vượt cầu sang Nhà Bếp, không chữ) | <img src="assets/thumbnail_kitchen_16x9.png" alt="Micro-World: Toy Room" width="230" /> |

---

Game Roblox co-op (1–4 người) tông **tươi sáng, mọi lứa tuổi**. Bạn bị thu nhỏ còn 2cm trong một ngôi nhà khổng lồ: đu dây kẹp giấy, nhảy trên bàn phím cơ, dụ Mèo Boss bằng dây chun, né lốc máy hút bụi và gom đủ 4 linh kiện để bật **Máy Phóng To** trên bậu cửa sổ.

> *EN — Tiny co-op survival: grapple with paperclips, bounce on keyboard keys, distract the Cat Boss with rubberbands, dodge the vacuum tornado and rebuild the Enlarger. Auto EN/VI.*

## Chơi thử trong Roblox Studio
1. Mở `Game_13_Micro_World_Toy_Room_MVP.rbxlx` bằng **Roblox Studio** → **Play (F5)**.
2. Mã quà: `TINYROOM13`, `PAPERCLIP`, `MEOWBOSS`.
3. Cửa hàng Robux đang ở chế độ **thử miễn phí trong Studio** (`DEV_FREE_TEST_IN_STUDIO = true`), không trừ Robux thật.

| Phím | Điện thoại | Tay cầm | Tác dụng |
|---|---|---|---|
| `E` | nút MÓC | `X` | Đu tới kẹp giấy vàng gần nhất (dây Beam 3D) |
| `F` | nút NÁ | `Y` | Bắn dây chun — Mèo Boss chạy theo vài giây |
| `R` | nút NHẶT | `R1` | Nhặt linh kiện / lắp vào Máy Phóng To |

## Có gì trong game
- **2 phòng nối tiếp:** Phòng Ngủ Khổng Lồ → Nhà Bếp Khổng Lồ (bếp nóng theo chu kỳ, máy nướng bánh nảy, hộp ngũ cốc làm cầu thang). Thoát phòng này sẽ sang phòng kia.
- **Mèo Boss có AI:** tuần tra → nghe tiếng ồn (tiếp đất mạnh, phím đàn, móc dây) → rình → **vồ** đúng chỗ bạn đứng. Thanh **TIẾNG ỒN** trên HUD cho biết bạn đang ồn cỡ nào.
- **Bàn phím cơ lò xo:** 24 phím lún xuống, kêu "tách", bật bạn lên cao.
- **Lốc bụi:** Máy Hút Bụi / Robot Lau Nhà chạy theo vòng, khi bật sẽ hút người chơi ở dưới sàn (hạt bụi xoáy vào trong).
- **Nhiệm vụ phụ:** 8 Nút Áo Vàng mỗi phòng, trượt thước kẻ từ giá sách xuống thảm.
- **Tiến trình:** 5 nâng cấp, 3 nhiệm vụ hằng ngày, quà đăng nhập 7 ngày, 7 thành tựu (BadgeService), skin dây (Bạc/Vàng/Cầu Vồng) và balo (Nút Áo/Đê Khâu).
- **An toàn dữ liệu:** không ghi đè hồ sơ khi DataStore tải lỗi; biên nhận DevProduct được lưu trước khi báo "đã giao".
- **Chống hack dịch chuyển:** server tự kiểm vận tốc; dịch chuyển xa bị kéo về và tạm khoá nhặt/lắp.

## Kiểm định (PowerShell)
```powershell
# Sinh lại map + .rbxlx/.rbxmx/sourcemap từ tools/map_data.py
python -X utf8 tools/build_roblox_artifacts.py
# 13 lớp kiểm định (cần rokit: rojo + selene)
python -X utf8 tools/verify_project.py
# Tuỳ chọn: bật unit test Luau và type check thật
$env:LUAU_BIN = "C:\tools\luau.exe"
$env:LUAU_LSP_BIN = "C:\tools\luau-lsp.exe"
$env:LUAU_DEFS = "C:\tools\globalTypes.d.luau"
python -X utf8 tools/verify_project.py
```
Thiếu `luau`/`luau-lsp` thì lớp 9–10 in `[SKIP]` (không tính là PASS).

## Cấu trúc
- `tools/map_data.py` — **nguồn duy nhất** của bản đồ (307 khối). Không sửa tay `MapLayout.luau`, `.rbxlx`, Command Bar.
- `tools/map_checks.py` — kiểm tra map: khối không kẹt trong vật thể, bậc cầu thang ≤ tầm nhảy, máy đặt đúng bậu, BFS tới được máy và mọi linh kiện.
- `src/shared` — cấu hình, kiểu, song ngữ, `Progression` (logic thuần).
- `src/server` — `ToyRoomSurvivalService` (gameplay), `CatBrain`, `GrappleMath`, `MovementValidator` (logic thuần, có test), DataStore, Monetization, SecurityGuard.
- `src/client` — `HudController`, `HudLayout` (bố cục thuần, có test 320–1920px), hiệu ứng & âm thanh.
- `tests/run.luau` — 24 nhóm test + fuzz (3000 quỹ đạo móc, 4000 mẫu chống teleport, 5000 tham số remote, rate limit 20s).
- `AUDIT_5_VONG.md` — nhật ký 5 vòng kiểm thử → sửa → đề xuất → nâng cấp.

## Việc chủ game cần làm trước khi LIVE (Pha 5.2)
1. Tạo GamePass/DevProduct trên Creator Hub, điền `assetId` vào `src/shared/MonetizationConfig.luau`.
2. Tạo 7 Badge, điền `badgeId` trong `GameConfig.ACHIEVEMENTS`.
3. Đặt `DEV_FREE_TEST_IN_STUDIO = false`, bật **Studio Access to API Services** để thử DataStore.
4. Playtest trong Studio (PC + giả lập điện thoại ≤ 392px), rồi Publish.

## Giới hạn hiện tại
- Chưa chạy trong Roblox Studio thật ở phiên này (máy không cài Studio); đã kiểm bằng type check strict, unit test, kiểm tra hình học map và Rojo build.
- Âm thanh dùng file có sẵn `rbxasset://sounds/...`; nên nghe thử lại trong Studio.
