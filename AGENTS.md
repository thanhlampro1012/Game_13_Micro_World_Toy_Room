# AGENTS.md — `Game_13_Micro_World_Toy_Room`

- 100% Luau `--!strict`, 0 `any`, 0 API cũ (`wait/spawn/delay/BodyVelocity/BodyGyro`, `AwardBadge`). Dùng `task.*`, `ApplyImpulse`, `AwardBadgeAsync`.
- **Map:** chỉ sửa `tools/map_data.py`, rồi chạy `tools/build_roblox_artifacts.py` (sinh `src/shared/MapLayout.luau`, `.rbxlx`, `.rbxmx`, Command Bar, sourcemap). Chạy `tools/map_checks.py` sau mọi thay đổi toạ độ.
- `Workspace.ToyRoomMap`: thư mục `Bedroom/*`, `Kitchen/*`, `Zones`; model `CatBoss` (PrimaryPart `CatBossBody`), `VacuumBot`, `MopBot`. Tên quan trọng: `GiantDeskTop`, `BookStep_1..5`, `Key_1..24`, `GiantBedPillow`, `RulerRamp`, `EnlargerMachine`, `EnlargerMachine_K`, `PaperclipAnchor_1..12`, `Part_*`, `GoldButton_B1..8/K1..8`, `StoveBurner_1..4`, `Zone_*`, `SpawnPad_BEDROOM/KITCHEN`.
- RemoteEvents (`ReplicatedStorage.ToyRoomRemotes`): `GrappleHook`, `FireRubberband`, `CollectPart`, `ShopAction(action, arg)`, `MonetizeRequest(kind, key)`, `SetLanguage`, `StateSync`, `ToastNotify` (chuỗi đã dịch), `FxCue` (`shake|flash|room|achievement|pounce_warn`).
- Mọi remote đi qua `SecurityGuard.checkRateLimit` + kiểm kiểu chuỗi. Server không tin vị trí client khi nhặt/lắp (dùng `MovementValidator`).
- Chữ hiển thị phải có trong `Localization.luau` (EN + VI, placeholder `{1}` khớp nhau). Toast server gọi `ToyRoomSurvivalService.notify(plr, key, args)`.
- Logic thuần (`Progression`, `CatBrain`, `GrappleMath`, `MovementValidator`, `HudLayout`) không gọi API Roblox để test được bằng `luau tests/run.luau`.
- Trước khi giao: `python -X utf8 tools/verify_project.py` phải hết `[PASS]` (lớp 9–10 cần `LUAU_BIN`, `LUAU_LSP_BIN`, `LUAU_DEFS`).
