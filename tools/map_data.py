#!/usr/bin/env python3
"""Nguồn dữ liệu map DUY NHẤT cho Game 13: Micro-World: Toy Room.

Mọi khối 3D của Phòng Ngủ và Nhà Bếp Khổng Lồ được khai báo ở đây. Từ danh sách này,
`build_roblox_artifacts.py` sinh ra 3 bản luôn khớp nhau:
  1. `src/shared/MapLayout.luau`      (MapBuilder dựng map khi chạy bằng Rojo)
  2. Workspace trong `*_MVP.rbxlx`     (mở Studio thấy map ngay ở chế độ Edit)
  3. `STUDIO_COMMAND_BAR_BUILD_MAP.luau` (dán vào Command Bar để dựng lại map)

Quy ước:
  - Đơn vị stud, toạ độ thế giới. `rot` là góc Euler độ, áp dụng như CFrame.Angles(rx, ry, rz).
  - `group` là đường dẫn thư mục bên trong `Workspace.ToyRoomMap` ("" = gốc).
    Nhóm bắt đầu bằng "@" là Model (ví dụ "@CatBoss"); khối có `primary=True` là PrimaryPart.
  - Tên các khối gameplay (Part_*, PaperclipAnchor_*, Zone_*, Key_*, GoldButton_*) phải duy nhất.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field

KITCHEN_X = 300.0  # Nhà Bếp đặt cách xa phòng ngủ, tường kín nên không nhìn thấy nhau


@dataclass
class P:
    name: str
    size: tuple[float, float, float]
    pos: tuple[float, float, float]
    color: tuple[int, int, int]
    mat: str = "SmoothPlastic"
    group: str = ""
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0)
    shape: str = "Block"  # Block | Ball | Cylinder
    collide: bool = True
    transp: float = 0.0
    cls: str = "Part"  # Part | SpawnLocation
    primary: bool = False
    tags: tuple[str, ...] = field(default_factory=tuple)


def _vcyl(name: str, diameter: float, height: float, pos: tuple[float, float, float], color: tuple[int, int, int], mat: str = "SmoothPlastic", group: str = "", **kw: object) -> P:
    """Hình trụ đứng (Roblox Cylinder nằm theo trục X nên xoay 90° quanh Z)."""
    return P(name, (height, diameter, diameter), pos, color, mat, group, rot=(0.0, 0.0, 90.0), shape="Cylinder", **kw)  # type: ignore[arg-type]


def _zone(name: str, size: tuple[float, float, float], pos: tuple[float, float, float], rot: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> P:
    """Vùng gameplay vô hình: server đọc CFrame/Size để biết vùng tuần tra, vùng nảy, vùng thước kẻ..."""
    return P(name, size, pos, (255, 255, 255), "SmoothPlastic", "Zones", rot=rot, collide=False, transp=1.0, tags=("zone",))


# ---------------------------------------------------------------------------
# PHÒNG NGỦ KHỔNG LỒ (gốc toạ độ 0,0,0) · tường x,z ∈ [-60, 60], cao 62
# ---------------------------------------------------------------------------
DESK_TOP_Y = 26.0
SILL_TOP_Y = 42.0
BOOK_H = 4.4


def bedroom() -> list[P]:
    g = "Bedroom"
    out: list[P] = [
        P("BedroomFloor", (120, 1, 120), (0, -0.5, 0), (214, 170, 120), "WoodPlanks", g),
        P("BedroomRug", (78, 0.3, 62), (0, 0.15, 20), (254, 243, 199), "Carpet", g),
        P("RugBorderN", (78, 0.34, 2), (0, 0.17, -10), (251, 146, 60), "Carpet", g),
        P("RugBorderS", (78, 0.34, 2), (0, 0.17, 50), (251, 146, 60), "Carpet", g),
        P("WallSouth", (120, 62, 2), (0, 31, 60), (254, 226, 226), "Plaster", g),
        P("WallWest", (2, 62, 120), (-60, 31, 0), (254, 249, 195), "Plaster", g),
        P("WallEast", (2, 62, 120), (60, 31, 0), (220, 252, 231), "Plaster", g),
        # Tường bắc có ô cửa sổ x ∈ [-22, 22], y ∈ [43, 58]
        P("WallNorthLeft", (38, 62, 2), (-41, 31, -60), (186, 230, 253), "Plaster", g),
        P("WallNorthRight", (38, 62, 2), (41, 31, -60), (186, 230, 253), "Plaster", g),
        P("WallNorthBelow", (44, 43, 2), (0, 21.5, -60), (186, 230, 253), "Plaster", g),
        P("WallNorthAbove", (44, 4, 2), (0, 60, -60), (186, 230, 253), "Plaster", g),
        P("Ceiling", (120, 1, 120), (0, 62.5, 0), (255, 251, 240), "Plaster", g),
        P("WindowGlass", (44, 15, 0.4), (0, 50.5, -60), (186, 230, 253), "Glass", g, collide=True, transp=0.75),
        P("WindowFrameTop", (46, 1.6, 2.6), (0, 58.2, -59.6), (255, 255, 255), "Wood", g),
        P("WindowFrameMid", (1.2, 15, 2.6), (0, 50.5, -59.6), (255, 255, 255), "Wood", g),
        P("SkyBackdrop", (160, 90, 1), (0, 45, -95), (125, 211, 252), "SmoothPlastic", g, collide=False),
        _vcyl("SkySun", 14, 1, (26, 64, -94), (254, 240, 138), "Neon", g, collide=False),
        P("CurtainLeft", (6, 26, 2), (-26, 47, -57.5), (244, 114, 182), "Fabric", g, collide=False),
        P("CurtainRight", (6, 26, 2), (26, 47, -57.5), (244, 114, 182), "Fabric", g, collide=False),
        P("CurtainRod", (64, 0.8, 0.8), (0, 61, -57.5), (148, 163, 184), "Metal", g, rot=(0, 0, 0)),
        # Bậu cửa sổ: mặt trên y = 42
        P("WindowSill", (46, 3, 14), (0, SILL_TOP_Y - 1.5, -52), (226, 232, 240), "Marble", g),
        # Máy Phóng To đặt ĐÚNG trên mặt bậu (đáy y = 42)
        P("EnlargerMachine", (10, 6, 8), (0, SILL_TOP_Y + 3, -52), (56, 189, 248), "Neon", g, collide=False, transp=0.2),
        P("EnlargerBase", (14, 1, 10), (0, SILL_TOP_Y + 0.5, -52), (71, 85, 105), "Metal", g),
        _vcyl("EnlargerLens", 5, 1.2, (0, SILL_TOP_Y + 3, -47.4), (224, 242, 254), "Glass", g, collide=False, transp=0.3),
        # Bàn học gỗ: mặt bàn y = 26, x ∈ [-44, 44], z ∈ [-46, -2]
        P("GiantDeskTop", (88, 3, 44), (0, DESK_TOP_Y - 1.5, -24), (180, 118, 66), "WoodPlanks", g),
        P("DeskLegFL", (5, 24, 5), (-38, 12, -8), (140, 88, 46), "Wood", g),
        P("DeskLegFR", (5, 24, 5), (38, 12, -8), (140, 88, 46), "Wood", g),
        P("DeskLegBL", (5, 24, 5), (-38, 12, -40), (140, 88, 46), "Wood", g),
        P("DeskLegBR", (5, 24, 5), (38, 12, -40), (140, 88, 46), "Wood", g),
        P("DeskDrawer", (20, 16, 30), (26, 14.5, -28), (161, 98, 7), "Wood", g),
        P("DeskDrawerKnob", (3, 1.5, 1.5), (26, 16, -12.6), (250, 204, 21), "Metal", g),
        # Bàn phím cơ khổng lồ (đế) — 24 phím lò xo sinh ở dưới
        P("GiantKeyboard", (31, 1.6, 12), (-8, DESK_TOP_Y + 0.8, -16), (30, 41, 59), "Plastic", g),
        # Màn hình máy tính
        P("MonitorBase", (12, 1, 7), (8, DESK_TOP_Y + 0.5, -38), (51, 65, 85), "Metal", g),
        P("MonitorNeck", (2, 11, 2), (8, DESK_TOP_Y + 6, -39.5), (51, 65, 85), "Metal", g),
        P("MonitorScreen", (32, 19, 1.6), (8, DESK_TOP_Y + 18, -41), (15, 23, 42), "SmoothPlastic", g),
        P("MonitorGlow", (30, 17, 0.2), (8, DESK_TOP_Y + 18, -40.1), (125, 211, 252), "Neon", g, collide=False, transp=0.35),
        # Cốc cà phê, đèn bàn, ống bút
        _vcyl("GiantCoffeeMug", 10, 11, (28, DESK_TOP_Y + 5.5, -14), (248, 250, 252), "SmoothPlastic", g),
        _vcyl("CoffeeSurface", 8.6, 0.3, (28, DESK_TOP_Y + 10.4, -14), (120, 53, 15), "SmoothPlastic", g),
        P("CoffeeMugHandle", (2, 6, 4), (33.6, DESK_TOP_Y + 5.5, -14), (248, 250, 252), "SmoothPlastic", g),
        _vcyl("DeskLampBase", 8, 1.2, (36, DESK_TOP_Y + 0.6, -38), (234, 88, 12), "Plastic", g),
        P("DeskLampArm", (1.2, 16, 1.2), (36, DESK_TOP_Y + 8.5, -38), (148, 163, 184), "Metal", g, rot=(0, 0, -15)),
        P("DeskLampHead", (7, 4, 7), (32.5, DESK_TOP_Y + 17, -36), (234, 88, 12), "Plastic", g, rot=(20, 0, 25)),
        _vcyl("PencilCup", 7, 9, (-36, DESK_TOP_Y + 4.5, -38), (99, 102, 241), "Plastic", g),
        P("PencilYellow", (1, 14, 1), (-37, DESK_TOP_Y + 9, -38), (250, 204, 21), "Wood", g, rot=(0, 0, 8)),
        P("PencilPink", (1, 13, 1), (-35, DESK_TOP_Y + 8.5, -37), (244, 114, 182), "Wood", g, rot=(6, 0, -6)),
        P("Notebook", (14, 1.2, 18), (-24, DESK_TOP_Y + 0.6, -32), (59, 130, 246), "Cardboard", g, rot=(0, 12, 0)),
        # Thước kẻ trượt ván: từ mép bàn (z=-2, y=26) xuống sàn (z=34) — Pha 3.1
        P("RulerRamp", (6, 0.6, 44.6), (-36, 13.3, 16), (253, 224, 71), "Plastic", g, rot=(35.5, 0, 0)),
        P("RulerMarks", (1.2, 0.62, 42), (-38.2, 13.32, 16), (30, 41, 59), "SmoothPlastic", g, rot=(35.5, 0, 0), collide=False),
        # Giường + Gối Khổng Lồ bật nảy (gối trên nệm)
        P("BedFrame", (30, 8, 46), (45, 4, 33), (139, 92, 246), "WoodPlanks", g),
        P("BedMattress", (28, 6, 44), (45, 11, 33), (248, 250, 252), "Fabric", g),
        P("BedBlanket", (28.4, 1, 26), (45, 14.2, 42), (125, 211, 252), "Fabric", g),
        P("GiantBedPillow", (22, 6, 14), (45, 17, 17), (147, 197, 253), "Fabric", g),
        P("BedHeadboard", (30, 26, 3), (45, 13, 9), (109, 40, 217), "WoodPlanks", g),
        # Góc mèo & trạm sạc máy hút bụi
        _vcyl("CatCushion", 18, 3, (-46, 1.5, 46), (244, 114, 182), "Fabric", g),
        _vcyl("ScratchPost", 4, 22, (-52, 11, 32), (194, 154, 108), "Fabric", g),
        P("ScratchPostTop", (9, 1.5, 9), (-52, 22.75, 32), (244, 114, 182), "Fabric", g),
        P("VacuumDock", (10, 5, 4), (52, 2.5, 56), (71, 85, 105), "Metal", g),
        # Đồ chơi trên thảm
        P("ToyBlockA", (6, 6, 6), (-22, 3, 44), (239, 68, 68), "Plastic", g, rot=(0, 18, 0)),
        P("ToyBlockB", (6, 6, 6), (-16, 3, 47), (59, 130, 246), "Plastic", g, rot=(0, -10, 0)),
        P("ToyBlockC", (6, 6, 6), (-19, 9, 45.5), (34, 197, 94), "Plastic", g, rot=(0, 30, 0)),
        P("ToyCarBody", (8, 3, 4), (16, 2.3, 8), (250, 204, 21), "Plastic", g, rot=(0, 25, 0)),
        P("ToyCarRoof", (4.5, 2, 3.6), (15.6, 4.6, 8.2), (59, 130, 246), "Glass", g, rot=(0, 25, 0), transp=0.3),
        P("ToyBox", (16, 10, 12), (-46, 5, 6), (56, 189, 248), "Plastic", g),
        P("ToyBoxLid", (17, 1.2, 13), (-46, 10.6, 6), (14, 116, 144), "Plastic", g),
        P("Bookshelf", (8, 40, 30), (-55, 20, -20), (161, 98, 7), "WoodPlanks", g),
    ]
    # Mép thảm
    for i, (x, z) in enumerate(((-36, -6), (36, -6), (-36, 46), (36, 46)), 1):
        out.append(_vcyl(f"RugTassel_{i}", 2, 0.4, (x, 0.32, z), (251, 146, 60), "Fabric", g, collide=False))
    # Kệ sách có sách nhiều màu
    shelf_colors = [(239, 68, 68), (59, 130, 246), (34, 197, 94), (245, 158, 11), (168, 85, 247), (236, 72, 153)]
    for i in range(6):
        out.append(P(f"ShelfBook_{i + 1}", (6, 9 + (i % 3), 3.2), (-50.5, 24 + (i % 3) * 0.5, -32 + i * 4.2), shelf_colors[i], "Cardboard", g))

    # Cầu thang chồng sách: 5 chồng ở x=-18, đi lên về phía MÉP TRƯỚC bàn (z=-2), không chui gầm bàn
    book_colors = [(239, 68, 68), (59, 130, 246), (34, 197, 94), (245, 158, 11), (168, 85, 247), (236, 72, 153)]
    for k in range(1, 6):
        zc = 2.5 + (5 - k) * 8.0  # stack 5 sát mép bàn (z ∈ [-1.5, 6.5])
        for j in range(1, k + 1):
            top = j == k
            nm = f"BookStep_{k}" if top else f"Book_{k}_{j}"
            col = book_colors[(k + j) % len(book_colors)]
            w = 16 - (j % 2) * 1.2
            yaw = ((k * 7 + j * 11) % 9) - 4 if not top else 0
            out.append(P(nm, (w, BOOK_H, 8), (-18, BOOK_H * (j - 0.5), zc), col, "Cardboard", "Bedroom/BookStairs", rot=(0, yaw, 0)))
            out.append(P(f"BookPages_{k}_{j}", (w - 1.2, BOOK_H - 0.8, 0.3), (-18, BOOK_H * (j - 0.5), zc + 4.0), (255, 251, 235), "Fabric", "Bedroom/BookStairs", rot=(0, yaw, 0), collide=False))

    # Bàn phím: 3 hàng × 8 phím = 24 phím lò xo (Pha 1.2)
    key_colors = [(254, 202, 202), (191, 219, 254), (187, 247, 208), (254, 240, 138), (233, 213, 255), (253, 186, 116)]
    n = 0
    for row in range(3):
        for col in range(8):
            n += 1
            x = -8 - 12.6 + col * 3.6
            z = -19.6 + row * 3.6
            out.append(P(f"Key_{n}", (3, 1.4, 3), (x, DESK_TOP_Y + 1.6 + 0.7, z), key_colors[(row + col) % len(key_colors)], "Plastic", "Bedroom/Keyboard", tags=("key",)))

    # 6 móc kẹp giấy (đu bằng [E]) — đều nằm NGOÀI mọi khối đặc
    anchors = [(-10, 32, -3), (14, 32, -3), (44, 31, 30), (-24, 38, -40), (30, 38, -42), (-12, 49, -51)]
    for i, (x, y, z) in enumerate(anchors, 1):
        out.append(P(f"PaperclipAnchor_{i}", (2.8, 2.8, 2.8), (x, y, z), (250, 204, 21), "Neon", "Bedroom/Anchors", shape="Ball", collide=False, tags=("anchor", "BEDROOM")))
        out.append(P(f"PaperclipLoop_{i}", (0.5, 4.2, 2.2), (x, y + 2.6, z), (203, 213, 225), "Metal", "Bedroom/Anchors", collide=False))

    # 4 linh kiện Máy Phóng To (phòng ngủ)
    parts = [("battery", (-46, 2.6, 24), (250, 204, 21)), ("button", (45, 22.4, 17), (249, 115, 22)), ("copper_coil", (-38, DESK_TOP_Y + 2.2, -24), (56, 189, 248)), ("prism", (34, DESK_TOP_Y + 2.2, -26), (168, 85, 247))]
    for pid, pos, col in parts:
        out.append(P(f"Part_{pid}", (3.5, 3.5, 3.5), pos, col, "Neon", "Bedroom/Parts", shape="Ball", collide=False, tags=("part", "BEDROOM")))

    # 8 Nút Áo Vàng trên thảm (nhiệm vụ phụ Pha 3.1)
    buttons = [(-30, 4), (-8, 12), (10, 22), (28, 2), (-34, 40), (-4, 44), (24, 46), (6, 0)]
    for i, (x, z) in enumerate(buttons, 1):
        out.append(_vcyl(f"GoldButton_B{i}", 2.4, 0.6, (x, 0.6, z), (250, 204, 21), "Foil", "Bedroom/GoldButtons", collide=False, tags=("goldbutton", "BEDROOM")))

    # Vùng gameplay vô hình
    out += [
        _zone("Zone_CatPatrol_BEDROOM", (30, 4, 40), (9, 2, 26)),
        _zone("Zone_VacuumPath_BEDROOM", (28, 4, 36), (8, 2, 26)),
        _zone("Zone_Bounce_Pillow", (22, 6, 14), (45, 23, 17)),
        _zone("Zone_RulerTop", (8, 8, 6), (-36, DESK_TOP_Y + 3, -1)),
        _zone("Zone_RulerBottom", (10, 8, 8), (-36, 3, 36)),
        _zone("Zone_RulerPath", (8, 6, 46), (-36, 15.74, 17.74), (35.5, 0, 0)),
        _zone("Zone_SafeLobby", (17, 8, 13), (-46, 15.2, 6)),
        P("SpawnPad_BEDROOM", (8, 0.2, 8), (0, 1.1, 32), (34, 197, 94), "Neon", "Zones", collide=False, transp=1.0, tags=("zone",)),
    ]
    out += [
        P("LobbyRailW", (0.6, 2.2, 12.6), (-54.2, 12.3, 6), (14, 116, 144), "Plastic", g),
        P("LobbyRailN", (16.6, 2.2, 0.6), (-46, 12.3, -0.2), (14, 116, 144), "Plastic", g),
        P("LobbyRailS", (16.6, 2.2, 0.6), (-46, 12.3, 12.2), (14, 116, 144), "Plastic", g),
        P("LobbySafeTrim", (0.5, 0.3, 12.2), (-37.7, 11.35, 6), (74, 222, 128), "Neon", g, collide=False),
    ]
    out.append(P("ToyRoomSpawn", (8, 1, 8), (-46, 11.7, 6), (34, 197, 94), "SmoothPlastic", g, cls="SpawnLocation"))
    return out


# ---------------------------------------------------------------------------
# NHÀ BẾP KHỔNG LỒ (Update 2 · Pha 3.2) · tâm x = 300, tường cao 70
# ---------------------------------------------------------------------------
COUNTER_TOP_Y = 34.0
TABLE_TOP_Y = 30.0
K_SILL_TOP_Y = 48.0


def kitchen() -> list[P]:
    g = "Kitchen"
    X = KITCHEN_X
    out: list[P] = []
    # Sàn gạch ca-rô 6×6
    for i in range(6):
        for j in range(6):
            col = (255, 255, 255) if (i + j) % 2 == 0 else (148, 163, 184)
            out.append(P(f"KitchenTile_{i}_{j}", (20, 1, 20), (X - 50 + i * 20, -0.5, -50 + j * 20), col, "CeramicTiles", "Kitchen/Floor"))
    out += [
        P("KWallSouth", (120, 70, 2), (X, 35, 60), (254, 215, 170), "Plaster", g),
        P("KWallWest", (2, 70, 120), (X - 60, 35, 0), (254, 240, 138), "Plaster", g),
        P("KWallEast", (2, 70, 120), (X + 60, 35, 0), (204, 251, 241), "Plaster", g),
        P("KWallNorthLeft", (44, 70, 2), (X - 38, 35, -60), (191, 219, 254), "Plaster", g),
        P("KWallNorthRight", (44, 70, 2), (X + 38, 35, -60), (191, 219, 254), "Plaster", g),
        P("KWallNorthBelow", (32, 49, 2), (X, 24.5, -60), (191, 219, 254), "Plaster", g),
        P("KWallNorthAbove", (32, 5, 2), (X, 67.5, -60), (191, 219, 254), "Plaster", g),
        P("KCeiling", (120, 1, 120), (X, 70.5, 0), (255, 251, 240), "Plaster", g),
        P("KWindowGlass", (32, 16, 0.4), (X, 57, -60), (186, 230, 253), "Glass", g, transp=0.75),
        P("KSkyBackdrop", (160, 100, 1), (X, 50, -95), (253, 186, 116), "SmoothPlastic", g, collide=False),
        P("KWindowSill", (34, 3, 12), (X, K_SILL_TOP_Y - 1.5, -53), (226, 232, 240), "Marble", g),
        P("EnlargerMachine_K", (10, 6, 8), (X, K_SILL_TOP_Y + 3, -53), (52, 211, 153), "Neon", g, collide=False, transp=0.2),
        P("EnlargerBase_K", (14, 1, 10), (X, K_SILL_TOP_Y + 0.5, -53), (71, 85, 105), "Metal", g),
        # Quầy bếp dọc tường bắc: mặt quầy y = 34, z ∈ [-60, -40]
        P("CounterCabinets", (100, 32, 18), (X, 16, -50), (125, 211, 252), "Wood", g),
        P("Countertop", (104, 2, 21), (X, COUNTER_TOP_Y - 1, -49.5), (241, 245, 249), "Marble", g),
        P("SinkBasin", (16, 0.4, 12), (X, COUNTER_TOP_Y + 0.1, -50), (148, 163, 184), "Metal", g, collide=False),
        P("FaucetNeck", (1.6, 10, 1.6), (X, COUNTER_TOP_Y + 5, -57), (203, 213, 225), "Metal", g),
        P("FaucetSpout", (1.6, 1.6, 7), (X, COUNTER_TOP_Y + 9.6, -54), (203, 213, 225), "Metal", g),
        # Bếp từ 4 vùng nóng (nguy hiểm theo chu kỳ)
        P("StoveTop", (22, 1, 18), (X + 36, COUNTER_TOP_Y + 0.5, -50), (30, 41, 59), "Glass", g),
        # Tủ lạnh cao
        P("Fridge", (18, 66, 26), (X + 50, 33, -6), (241, 245, 249), "Metal", g),
        P("FridgeHandle", (1.4, 20, 1.4), (X + 40.5, 40, -16), (148, 163, 184), "Metal", g),
        P("FridgeMagnetA", (0.6, 4, 4), (X + 40.7, 48, -2), (239, 68, 68), "Plastic", g, collide=False),
        P("FridgeMagnetB", (0.6, 3, 5), (X + 40.7, 30, 4), (34, 197, 94), "Plastic", g, collide=False),
        # Bàn ăn giữa phòng: mặt bàn y = 30
        P("KitchenTable", (44, 2, 30), (X - 4, TABLE_TOP_Y - 1, 14), (180, 118, 66), "WoodPlanks", g),
        P("KTableLegA", (3, 28, 3), (X - 23, 14, 2), (140, 88, 46), "Wood", g),
        P("KTableLegB", (3, 28, 3), (X + 15, 14, 2), (140, 88, 46), "Wood", g),
        P("KTableLegC", (3, 28, 3), (X - 23, 14, 26), (140, 88, 46), "Wood", g),
        P("KTableLegD", (3, 28, 3), (X + 15, 14, 26), (140, 88, 46), "Wood", g),
        P("Toaster", (10, 8, 7), (X + 8, TABLE_TOP_Y + 4, 8), (226, 232, 240), "Metal", g),
        P("ToasterSlot", (6, 0.2, 1.2), (X + 8, TABLE_TOP_Y + 8.05, 8), (15, 23, 42), "SmoothPlastic", g, collide=False),
        P("FruitBowl", (10, 3, 10), (X - 14, TABLE_TOP_Y + 1.5, 20), (244, 114, 182), "Plastic", g),
        P("Apple", (4, 4, 4), (X - 15, TABLE_TOP_Y + 4.5, 19), (239, 68, 68), "SmoothPlastic", g, shape="Ball"),
        P("ChairSeat", (14, 2, 14), (X - 4, 17, 42), (234, 88, 12), "Wood", g),
        P("ChairBack", (14, 18, 2), (X - 4, 27, 48), (234, 88, 12), "Wood", g),
        P("ChairLegA", (2, 16, 2), (X - 10, 8, 36), (154, 52, 18), "Wood", g),
        P("ChairLegB", (2, 16, 2), (X + 2, 8, 36), (154, 52, 18), "Wood", g),
        P("ChairLegC", (2, 16, 2), (X - 10, 8, 48), (154, 52, 18), "Wood", g),
        P("ChairLegD", (2, 16, 2), (X + 2, 8, 48), (154, 52, 18), "Wood", g),
        P("SpiceRack", (16, 6, 4), (X - 30, COUNTER_TOP_Y + 3, -58), (161, 98, 7), "Wood", g),
        P("CookieJar", (8, 10, 8), (X - 40, COUNTER_TOP_Y + 5, -48), (253, 230, 138), "Glass", g, transp=0.25),
    ]
    # Cầu thang hộp ngũ cốc lên bàn ăn (bậc cao 5)
    box_cols = [(239, 68, 68), (250, 204, 21), (59, 130, 246), (34, 197, 94), (168, 85, 247)]
    for k in range(1, 6):
        h = 5.0 * k
        out.append(P(f"CerealBox_{k}", (12, h, 7), (X - 34 + (5 - k) * 0.0, h / 2, 34 - (k - 1) * 7.0 - 3.5 + 0.0), box_cols[k - 1], "Cardboard", "Kitchen/CerealStairs"))
    for i in range(4):
        x = X + 31 + (i % 2) * 10
        z = -55 + (i // 2) * 9
        out.append(_vcyl(f"StoveBurner_{i + 1}", 7, 0.3, (x, COUNTER_TOP_Y + 1.15, z), (127, 29, 29), "Neon", g, collide=False, tags=("burner",)))
        out.append(_zone(f"Zone_Stove_{i + 1}", (7, 5, 7), (x, COUNTER_TOP_Y + 3.5, z)))

    anchors = [(X - 22, 36, 4), (X + 12, 40, 2), (X - 30, 42, -42), (X + 20, 42, -42), (X - 10, 54, -52), (X + 36, 42, -46)]
    for i, (x, y, z) in enumerate(anchors, 7):
        out.append(P(f"PaperclipAnchor_{i}", (2.8, 2.8, 2.8), (x, y, z), (250, 204, 21), "Neon", "Kitchen/Anchors", shape="Ball", collide=False, tags=("anchor", "KITCHEN")))
        out.append(P(f"PaperclipLoop_{i}", (0.5, 4.2, 2.2), (x, y + 2.6, z), (203, 213, 225), "Metal", "Kitchen/Anchors", collide=False))

    parts = [("gear", (X + 2, TABLE_TOP_Y + 2.2, 22), (234, 179, 8)), ("magnet", (X + 30, COUNTER_TOP_Y + 3.4, -44), (239, 68, 68)), ("bulb", (X - 12, K_SILL_TOP_Y + 2.2, -53), (254, 240, 138)), ("spring", (X - 44, 2.2, 22), (148, 163, 184))]
    for pid, pos, col in parts:
        out.append(P(f"Part_{pid}", (3.5, 3.5, 3.5), pos, col, "Neon", "Kitchen/Parts", shape="Ball", collide=False, tags=("part", "KITCHEN")))

    buttons = [(-40, -20), (-20, -6), (0, -24), (24, -28), (-44, 46), (16, 50), (34, 30), (44, 12)]
    for i, (dx, z) in enumerate(buttons, 1):
        out.append(_vcyl(f"GoldButton_K{i}", 2.4, 0.6, (X + dx, 0.3, z), (250, 204, 21), "Foil", "Kitchen/GoldButtons", collide=False, tags=("goldbutton", "KITCHEN")))

    out += [
        _zone("Zone_CatPatrol_KITCHEN", (56, 4, 40), (X + 4, 2, 6)),
        _zone("Zone_VacuumPath_KITCHEN", (52, 4, 36), (X + 4, 2, 6)),
        _zone("Zone_Bounce_Toaster", (10, 4, 7), (X + 8, TABLE_TOP_Y + 10, 8)),
        P("SpawnPad_KITCHEN", (8, 0.2, 8), (X - 20, 1.1, 46), (52, 211, 153), "Neon", "Zones", collide=False, transp=1.0, tags=("zone",)),
    ]
    return out


# ---------------------------------------------------------------------------
# MODEL ĐỘNG: Mèo Boss & robot dọn dẹp (server di chuyển bằng Model:PivotTo)
# ---------------------------------------------------------------------------
def cat_boss(x: float = 14.0, z: float = 30.0) -> list[P]:
    g = "@CatBoss"
    orange = (249, 115, 22)
    dark = (194, 65, 12)
    out = [
        P("CatBossBody", (12, 8, 18), (x, 8, z), orange, "Fabric", g, collide=False, primary=True),
        P("CatBossHead", (10, 9, 9), (x, 13, z - 11), (251, 146, 60), "Fabric", g, collide=False),
        P("CatBossMuzzle", (5, 3, 2), (x, 11.5, z - 16), (255, 237, 213), "Fabric", g, collide=False),
        P("CatBossNose", (1.4, 1, 0.6), (x, 12.8, z - 17.1), (244, 114, 182), "SmoothPlastic", g, collide=False),
        P("CatBossEarL", (3, 4, 2), (x - 3, 19, z - 11), dark, "Fabric", g, rot=(0, 0, 12), collide=False),
        P("CatBossEarR", (3, 4, 2), (x + 3, 19, z - 11), dark, "Fabric", g, rot=(0, 0, -12), collide=False),
        P("CatBossEyeL", (2.2, 2.2, 1), (x - 2.5, 14.5, z - 15.6), (34, 197, 94), "Neon", g, collide=False),
        P("CatBossEyeR", (2.2, 2.2, 1), (x + 2.5, 14.5, z - 15.6), (34, 197, 94), "Neon", g, collide=False),
        P("CatBossTail", (2, 2, 14), (x, 14, z + 14), dark, "Fabric", g, rot=(-40, 0, 0), collide=False),
        P("CatBossStripeA", (12.2, 1.2, 2), (x, 11.5, z - 2), dark, "Fabric", g, collide=False),
        P("CatBossStripeB", (12.2, 1.2, 2), (x, 11.5, z + 4), dark, "Fabric", g, collide=False),
    ]
    for i, (dx, dz) in enumerate(((-4, -6), (4, -6), (-4, 6), (4, 6)), 1):
        out.append(P(f"CatBossLeg_{i}", (3, 5, 3), (x + dx, 2.5, z + dz), orange, "Fabric", g, collide=False))
        out.append(P(f"CatBossPaw_{i}", (3.4, 1.2, 3.8), (x + dx, 0.6, z + dz - 0.3), (255, 237, 213), "Fabric", g, collide=False))
    return out


def cleaner_bot(model: str, x: float, z: float, body_col: tuple[int, int, int], accent: tuple[int, int, int]) -> list[P]:
    g = f"@{model}"
    return [
        _vcyl(model, 12, 3.4, (x, 2.0, z), body_col, "Metal", g, collide=False, primary=True),
        _vcyl(f"{model}Cap", 9, 0.6, (x, 4.0, z), accent, "SmoothPlastic", g, collide=False),
        _vcyl(f"{model}Led", 1.6, 0.4, (x, 4.4, z - 2.5), (34, 211, 238), "Neon", g, collide=False),
        P(f"{model}Bumper", (10, 2.2, 1.2), (x, 1.6, z - 5.7), (30, 41, 59), "Rubber", g, collide=False),
        _vcyl(f"{model}WarningRing", 22, 0.4, (x, 0.25, z), (239, 68, 68), "Neon", g, collide=False, transp=0.7),
    ]


def build_layout() -> list[P]:
    parts = bedroom() + kitchen() + cat_boss() + cleaner_bot("VacuumBot", 20.0, 48.0, (71, 85, 105), (148, 163, 184)) + cleaner_bot("MopBot", KITCHEN_X + 30.0, 30.0, (14, 116, 144), (125, 211, 252))
    names = [p.name for p in parts]
    dup = {n for n in names if names.count(n) > 1}
    assert not dup, f"Tên khối bị trùng: {sorted(dup)}"
    return parts


# ---------------------------------------------------------------------------
# Toán học dùng chung cho build & kiểm tra hình học
# ---------------------------------------------------------------------------
def rot_matrix(rot: tuple[float, float, float]) -> list[list[float]]:
    """R = Rx · Ry · Rz — khớp CFrame.Angles(rx, ry, rz) / CFrame.fromEulerAnglesXYZ."""
    rx, ry, rz = (math.radians(a) for a in rot)
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    rxm = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    rym = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rzm = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]

    def mul(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]

    return mul(mul(rxm, rym), rzm)


if __name__ == "__main__":
    lay = build_layout()
    print(f"{len(lay)} khối · {sum(1 for p in lay if 'zone' in p.tags)} vùng · {sum(1 for p in lay if 'anchor' in p.tags)} móc")
