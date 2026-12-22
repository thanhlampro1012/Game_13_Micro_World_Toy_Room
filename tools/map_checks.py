#!/usr/bin/env python3
"""Pha 0.2 · Kiểm tra hình học map không cần mở Studio (Game 13: Micro-World: Toy Room).

Đọc trực tiếp `tools/map_data.py` (nguồn sinh ra .rbxlx) và các hằng số trong GameConfig.luau:
  1. Móc kẹp, linh kiện, Nút Áo Vàng không bị chôn trong khối đặc.
  2. Cầu thang chồng sách / hộp ngũ cốc: mỗi bậc cao ≤ bước nhảy, liền kề, KHÔNG chui gầm bàn.
  3. Máy Phóng To nằm đúng trên mặt bậu cửa sổ.
  4. Đồ thị di chuyển (đi bộ, nhảy, rơi, móc kẹp): từ điểm hồi sinh tới được Máy Phóng To và đủ 4 linh kiện của mỗi phòng.
Thoát mã 1 nếu có lỗi.
"""
from __future__ import annotations

import math
import re
import sys
from collections import deque
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from map_data import KITCHEN_X, P, build_layout, rot_matrix  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent


def cfg_number(name: str) -> float:
    txt = (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
    m = re.search(rf"\b{name}\s*=\s*([0-9.]+)", txt)
    assert m, f"GameConfig thiếu {name}"
    return float(m.group(1))


GRAPPLE_RANGE = cfg_number("GRAPPLE_BASE_RANGE")
PART_RANGE = cfg_number("PART_GRAB_RANGE")
MACHINE_RANGE = cfg_number("MACHINE_RANGE")
JUMP_HEIGHT = cfg_number("JUMP_HEIGHT")
MAX_RISE = JUMP_HEIGHT - 1.0  # chừa biên an toàn 1 stud
CHAR_CENTER = 1.6  # tâm nhân vật thu nhỏ 0.55 cách mặt đứng ~1.6 stud


def local_point(p: P, pt: tuple[float, float, float]) -> tuple[float, float, float]:
    r = rot_matrix(p.rot)
    d = (pt[0] - p.pos[0], pt[1] - p.pos[1], pt[2] - p.pos[2])
    # R^T · d
    return (sum(r[k][0] * d[k] for k in range(3)), sum(r[k][1] * d[k] for k in range(3)), sum(r[k][2] * d[k] for k in range(3)))


def sphere_hits(p: P, center: tuple[float, float, float], radius: float) -> bool:
    lp = local_point(p, center)
    if p.shape == "Ball":
        return math.dist(center, p.pos) < radius + min(p.size) / 2 - 0.05
    if p.shape == "Cylinder":
        # trục X cục bộ
        half_len, rad = p.size[0] / 2, min(p.size[1], p.size[2]) / 2
        dx = max(0.0, abs(lp[0]) - half_len)
        dr = max(0.0, math.hypot(lp[1], lp[2]) - rad)
        return math.hypot(dx, dr) < radius - 0.05
    q = [max(0.0, abs(lp[i]) - p.size[i] / 2) for i in range(3)]
    return math.sqrt(sum(v * v for v in q)) < radius - 0.05


class Surface:
    def __init__(self, p: P) -> None:
        self.name = p.name
        r = rot_matrix(p.rot)
        hx, hy, hz = (s / 2 for s in p.size)
        xs, ys, zs = [], [], []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    lx, ly, lz = sx * hx, sy * hy, sz * hz
                    xs.append(p.pos[0] + r[0][0] * lx + r[0][1] * ly + r[0][2] * lz)
                    ys.append(p.pos[1] + r[1][0] * lx + r[1][1] * ly + r[1][2] * lz)
                    zs.append(p.pos[2] + r[2][0] * lx + r[2][1] * ly + r[2][2] * lz)
        self.x0, self.x1, self.z0, self.z1 = min(xs), max(xs), min(zs), max(zs)
        self.top = max(ys)
        self.room = "KITCHEN" if p.pos[0] > KITCHEN_X / 2 else "BEDROOM"

    def gap(self, o: "Surface") -> float:
        dx = max(0.0, max(self.x0, o.x0) - min(self.x1, o.x1))
        dz = max(0.0, max(self.z0, o.z0) - min(self.z1, o.z1))
        return math.hypot(dx, dz)

    def dist_to(self, pt: tuple[float, float, float]) -> float:
        cx = min(max(pt[0], self.x0), self.x1)
        cz = min(max(pt[2], self.z0), self.z1)
        return math.dist((cx, self.top + CHAR_CENTER, cz), pt)

    def covers(self, x: float, z: float, pad: float = 0.0) -> bool:
        return self.x0 - pad <= x <= self.x1 + pad and self.z0 - pad <= z <= self.z1 + pad


def main() -> int:
    layout = build_layout()
    by = {p.name: p for p in layout}
    errors: list[str] = []
    solids = [p for p in layout if p.collide and p.transp < 1.0 and p.cls == "Part"]

    # 1) Điểm gameplay không bị chôn
    for p in layout:
        if any(t in p.tags for t in ("anchor", "part", "goldbutton")):
            rad = min(p.size) / 2
            for s in solids:
                if sphere_hits(s, p.pos, rad):
                    errors.append(f"{p.name} bị chôn trong {s.name}")
    print(f"[{'PASS' if not errors else 'FAIL'}] 1/4 Móc kẹp, linh kiện, Nút Áo Vàng nằm ngoài khối đặc")

    # 2) Cầu thang
    e0 = len(errors)

    def check_stairs(prefix: str, count: int, target: str) -> None:
        steps = [Surface(by[f"{prefix}{k}"]) for k in range(1, count + 1)]
        tgt = Surface(by[target])
        tgt_bottom = by[target].pos[1] - by[target].size[1] / 2
        for a, b in zip(steps, steps[1:]):
            if b.top - a.top > MAX_RISE:
                errors.append(f"{b.name} cao hơn {a.name} {b.top - a.top:.1f} > {MAX_RISE}")
            if a.gap(b) > 1.0:
                errors.append(f"{a.name}→{b.name} hở {a.gap(b):.1f} stud")
        last = steps[-1]
        if tgt.top - last.top > MAX_RISE or tgt.top - last.top < 0:
            errors.append(f"{last.name}→{target} chênh {tgt.top - last.top:.1f}")
        if last.gap(tgt) > 2.0:
            errors.append(f"{last.name}→{target} hở {last.gap(tgt):.1f}")
        for s in steps:
            overlap_x = min(s.x1, tgt.x1) - max(s.x0, tgt.x0)
            overlap_z = min(s.z1, tgt.z1) - max(s.z0, tgt.z0)
            if overlap_x > 0.01 and overlap_z > 0.01 and s.top < tgt_bottom:
                errors.append(f"{s.name} nằm DƯỚI GẦM {target} (đỉnh {s.top:.1f} < đáy {tgt_bottom:.1f})")

    check_stairs("BookStep_", 5, "GiantDeskTop")
    check_stairs("CerealBox_", 5, "KitchenTable")
    print(f"[{'PASS' if len(errors) == e0 else 'FAIL'}] 2/4 Cầu thang sách & hộp ngũ cốc (bậc ≤ {MAX_RISE} stud, không chui gầm bàn)")

    # 3) Máy Phóng To trên bậu
    e0 = len(errors)
    for mach, sill in (("EnlargerMachine", "WindowSill"), ("EnlargerMachine_K", "KWindowSill")):
        m, s = by[mach], by[sill]
        bottom = m.pos[1] - m.size[1] / 2
        top = s.pos[1] + s.size[1] / 2
        if abs(bottom - top) > 0.05:
            errors.append(f"{mach} lệch mặt {sill}: đáy {bottom:.2f} vs mặt {top:.2f}")
        ss = Surface(s)
        if not (ss.covers(m.pos[0] - m.size[0] / 2, m.pos[2]) and ss.covers(m.pos[0] + m.size[0] / 2, m.pos[2])):
            errors.append(f"{mach} tràn khỏi {sill}")
    print(f"[{'PASS' if len(errors) == e0 else 'FAIL'}] 3/4 Máy Phóng To đặt đúng trên bậu cửa sổ")

    # 4) Đồ thị di chuyển
    e0 = len(errors)
    surfaces = [Surface(p) for p in solids if abs(p.rot[0]) < 1 and abs(p.rot[2]) < 1 and p.size[0] >= 2 and p.size[2] >= 2 and "Wall" not in p.name and "Ceiling" not in p.name and "Glass" not in p.name]
    anchors = [p for p in layout if "anchor" in p.tags]
    for room, start_name, machine, parts in (
        ("BEDROOM", "BedroomRug", "EnlargerMachine", [p for p in layout if "part" in p.tags and "BEDROOM" in p.tags]),
        ("KITCHEN", "KitchenTile_1_5", "EnlargerMachine_K", [p for p in layout if "part" in p.tags and "KITCHEN" in p.tags]),
    ):
        rs = [s for s in surfaces if s.room == room]
        start = next(s for s in rs if s.name == start_name)
        seen = {start.name}
        q = deque([start])
        while q:
            a = q.popleft()
            nxt: list[Surface] = []
            for b in rs:
                if b.name in seen:
                    continue
                rise = b.top - a.top
                g = a.gap(b)
                if (rise <= MAX_RISE and g <= 3.0) or (rise < 0 and g <= 8.0):
                    nxt.append(b)
            for an in anchors:
                if room not in an.tags or a.dist_to(an.pos) > GRAPPLE_RANGE:
                    continue
                below = [s for s in rs if s.covers(an.pos[0], an.pos[2], 1.5) and s.top < an.pos[1]]
                if below:
                    nxt.append(max(below, key=lambda s: s.top))
            for b in nxt:
                if b.name not in seen:
                    seen.add(b.name)
                    q.append(b)
        reach = [s for s in rs if s.name in seen]
        m = by[machine]
        if not any(s.dist_to(m.pos) <= MACHINE_RANGE for s in reach):
            errors.append(f"{room}: không tới được {machine}")
        for pt in parts:
            if not any(s.dist_to(pt.pos) <= PART_RANGE for s in reach):
                errors.append(f"{room}: không nhặt được {pt.name}")
        print(f"      {room}: tới được {len(reach)}/{len(rs)} mặt đứng")
    print(f"[{'PASS' if len(errors) == e0 else 'FAIL'}] 4/4 Từ điểm hồi sinh tới Máy Phóng To và đủ linh kiện (móc tầm {GRAPPLE_RANGE:.0f}, nhặt {PART_RANGE:.0f})")

    for e in errors:
        print("  ✗", e)
    print("=== MAP CHECKS:", "ALL PASS ===" if not errors else f"{len(errors)} LỖI ===")
    return 0 if not errors else 1


if __name__ == "__main__":
    raise SystemExit(main())
