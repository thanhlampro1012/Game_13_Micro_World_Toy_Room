# Release Checklist — Micro-World: Toy Room

Danh sách kiểm tra kỹ thuật, playtest Studio và chuẩn bị media DevOrbit trước khi publish public.

## 1. Kiểm tra tự động
- [x] `Python 3.13`, `Rojo 7.4.4`, `Selene 0.27.1`, `Lune 0.8.9`, `luau-lsp` hoạt động đầy đủ.
- [x] `python -X utf8 tools/build_roblox_artifacts.py` đồng bộ 3 lớp (`src/`, `_MVP.rbxlx`, `_Package.rbxmx`).
- [x] `python -X utf8 tools/verify_project.py` đạt **`13/13 CHECKS`** (`lune`: 24/24 passed, `luau-lsp` 0 lỗi, `map_checks.py` ALL PASS, Selene 0/0, Rojo OK).
- [x] CI `.github/workflows/ci.yml` tự cài Rokit + Lune + `luau-lsp` và chạy kiểm định 13 lớp mỗi lần push.
- [x] `DataProfileService` có `sessionLock`, `ProcessReceipt` atomic qua DataStore v2.

## 2. Playtest Matrix (Roblox Studio / Private Server)
- [ ] **Safe Toy-Box Lobby & 10s đầu (Pha 1):** Spawn trên `ToyBoxLid` có lan can `LobbyRailW/N/S`, `inLobby` miễn nhiễm Mèo / Máy Hút Bụi / Bếp, bấm `EnterGame` hoặc rời `Zone_SafeLobby` tự vào trận; Title/Loading Overlay + camera orbit căn phòng.
- [ ] **Đọc hiểu trong trận (Pha 2):** `WaypointController` 3D chỉ 4 linh kiện + Máy Phóng To, vòng đỏ cảnh báo điểm đáp Mèo vồ (`pounce_warn`), lớp phủ `CdFill` trên nút Hook / Sling, chấm đỏ `RedDot` trên Shop & `toastQueue`.
- [ ] **Thẩm mỹ Toybox Pastel / Sticker (Pha 3):** Shop **4 tab** (`GIFTS`, `UPG`, `SKINS`, `VIP`), `ViewportFrame` 3D xoay được cho **6 skin Balo / Kẹp giấy**, modal **Settings** (Language, BGM, SFX, Reduce Motion, How to Play), hiệu ứng nhấn `UIScale` và giảm rung khi bật Reduce Motion.
- [ ] **Gameplay lõi:** Đu dây kẹp giấy `Beam`, phím đàn lò xo `Key_*`, Mèo Boss AI (PATROL/STALK/POUNCE/RECOVER/DISTRACTED), lốc bụi `DustVortex`, nút vàng + trượt thước kẻ, chuyển phòng **Ngủ ↔ Nhà Bếp**.
- [ ] **High Ping (`200–250ms`) & Edge Cases:** Kiểm tra `MovementValidator` không chặn nhầm khi đu dây/nhặt/lắp; máy hút bụi không teleport lỗi; rejoin giữ nguyên Xu, nâng cấp, skin, chuỗi ngày, thành tựu.

### Device Emulator (bắt buộc kiểm cả **VI** và **EN**)
| Cỡ màn hình | Chế độ | Kiểm tra chính | VI | EN |
| :--- | :--- | :--- | :---: | :---: |
| `320×568` | Dọc · Touch | `topBar` 2 hàng (4 nút ≥ 44px), 3 nút `[E]/[F]/[R]` không đè joystick/jump | [ ] | [ ] |
| `390×844` | Dọc · Touch | Thanh tiếng ồn + trạng thái Mèo gọn rõ, Shop 4 tab & Settings không tràn | [ ] | [ ] |
| `844×390` | Ngang · Touch | Roblox topbar inset `58px` không cắt modal, `ViewportFrame` đủ chỗ | [ ] | [ ] |
| `768×1024` | iPad | `topBar` 1 hàng, nút hành động dễ chạm bằng ngón cái | [ ] | [ ] |
| `1920×1080` | PC | Camera orbit mở đầu, âm lượng BGM/SFX ổn định, phím tắt mượt | [ ] | [ ] |

## 3. Asset ID thật trước khi Publish LIVE
Điền đủ **6 Asset ID** vào `src/shared/MonetizationConfig.luau` rồi đặt `DEV_FREE_TEST_IN_STUDIO = false`:

| Loại | Key | Giá | Asset ID |
| :--- | :--- | :---: | :---: |
| GamePass | `vip_explorer` | 149 R$ | `0` |
| GamePass | `double_coins` | 199 R$ | `0` |
| GamePass | `golden_clip` | 99 R$ | `0` |
| DevProduct | `coins_s` (+550 Xu) | 49 R$ | `0` |
| DevProduct | `coins_l` (+2,200 Xu) | 149 R$ | `0` |
| DevProduct | `distract_cat` (Ném Đèn Laser Dụ Mèo) | 29 R$ | `0` |

*(Tùy chọn)* Điền **7 `badgeId`** vào `ACHIEVEMENTS` trong `src/shared/GameConfig.luau`: `first_escape`, `escape_10`, `kitchen_escape`, `pianist`, `cat_tamer`, `button_hoarder`, `ruler_rider`.

Chạy cổng kiểm tra cuối trước khi mở public:
```powershell
python -X utf8 tools/build_roblox_artifacts.py; python -X utf8 tools/verify_project.py --release
```

## 4. Ảnh thật & Clip cho Roblox / DevOrbit
- [ ] Icon `512×512` và 3 ảnh in-game thật (tỉ lệ `16:9`, thay nhãn `MAP RENDER` trên DevOrbit):
  1. Cảnh **Safe Toy-Box Lobby + Title Overlay** nhìn bao quát phòng đồ chơi.
  2. Cảnh **đu dây kẹp giấy qua bàn phím / Mèo Boss** kèm vòng đỏ cảnh báo vồ.
  3. Cảnh **Nhà Bếp Khổng Lồ** hoặc **Shop 4 tab `SKINS` 3D pastel**.
- [ ] Quay 1 clip `10–15s` cảnh trượt thước kẻ / né cú vồ của Mèo Boss.
- [ ] Thay ảnh `D:\GITHUB\DevOrbit\media\covers\micro-world-toy-room.jpg` (và thêm ảnh vào `screens/`), sau đó chạy trong `D:\GITHUB\DevOrbit`:
```powershell
python scripts/media_variants.py; python scripts/media_variants.py --check
```
- [ ] Mô tả EN/VI, bảng phân loại độ tuổi, quyền Audio & Badge, kiểm tra private server trước khi mở public.
