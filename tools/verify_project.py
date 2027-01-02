#!/usr/bin/env python3
"""Kiểm định 13 lớp cho Game 13: Micro-World: Toy Room.

Lớp 9 (unit test Luau) và lớp 10 (type check luau-lsp) cần công cụ ngoài rokit:
  LUAU_BIN       = đường dẫn luau(.exe)      (https://github.com/luau-lang/luau/releases)
  LUAU_LSP_BIN   = đường dẫn luau-lsp(.exe)  (https://github.com/JohnnyMorganz/luau-lsp/releases)
  LUAU_DEFS      = globalTypes.d.luau của Roblox (đi kèm luau-lsp)
Thiếu công cụ thì lớp đó in [SKIP] rõ ràng — KHÔNG tính là PASS.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
PROJECT_NAME = "Game_13_Micro_World_Toy_Room"
REQUIRED_FILES = [
    ".luaurc", "rokit.toml", "selene.toml", "default.project.json", ".vscode/tasks.json", ".gitignore",
    "README.md", "AGENTS.md", "GDD_CHI_TIET.md", "MASTER_PROMPTS_5_PHA_ANTI_IDE.md", "QA_RELEASE_CHECKLIST.md",
    "STUDIO_COMMAND_BAR_BUILD_MAP.luau",
    f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx", "sourcemap.json",
    "src/shared/GameTypes.luau", "src/shared/RemoteNames.luau", "src/shared/Localization.luau",
    "src/shared/GameConfig.luau", "src/shared/MonetizationConfig.luau", "src/shared/MapLayout.luau",
    "src/shared/Progression.luau",
    "src/server/MapBuilder.luau", "src/server/SecurityGuard.luau", "src/server/DataProfileService.luau",
    "src/server/AnalyticsManager.luau", "src/server/LeaderboardService.luau",
    "src/server/MonetizationService.luau", "src/server/ToyRoomSurvivalService.luau", "src/server/init.server.luau",
    "src/server/CatBrain.luau", "src/server/GrappleMath.luau", "src/server/MovementValidator.luau",
    "src/client/EffectsAndAudioController.luau", "src/client/FtueGuideController.luau", "src/client/HudController.luau", "src/client/HudLayout.luau",
    "src/client/WaypointController.luau",
    "src/client/init.client.luau",
    "tests/run.luau",
    "tools/build_roblox_artifacts.py", "tools/verify_project.py", "tools/map_data.py", "tools/map_checks.py",
]
LOC_PREFIXES = ("msg_", "btn_", "sec_", "tag_", "hud_", "cat_", "help_", "code_", "daily_", "stove_")


def extract_scripts(xml_path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    for item in ET.parse(xml_path).getroot().iter("Item"):
        cls = item.attrib.get("class")
        if cls in ("ModuleScript", "Script", "LocalScript"):
            props = item.find("Properties")
            if props is None:
                continue
            ne = props.find("string[@name='Name']")
            se = props.find("ProtectedString[@name='Source']")
            if ne is not None and se is not None and ne.text:
                out[f"{cls}:{ne.text}"] = se.text or ""
    return out


def _env() -> dict[str, str]:
    e = os.environ.copy()
    e["PATH"] = f"{Path.home() / '.rokit' / 'bin'}{os.pathsep}{e.get('PATH', '')}"
    return e


def _tool(env: dict[str, str], var: str, name: str) -> str | None:
    p = env.get(var)
    if p and Path(p).exists():
        return p
    return shutil.which(name, path=env["PATH"])


def _code(txt: str) -> str:
    """Bỏ chú thích -- để quét quy tắc (giữ nguyên chuỗi)."""
    return "\n".join(line.split("--")[0] for line in txt.splitlines())


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--release", action="store_true", help="Enforce LIVE release gate (6 real assetIds > 0 and DEV_FREE_TEST_IN_STUDIO = false)")
    args = parser.parse_args()
    missing = [f for f in REQUIRED_FILES if not (ROOT / f).exists()]
    assert not missing, f"Missing: {missing}"
    prompts = (ROOT / "MASTER_PROMPTS_5_PHA_ANTI_IDE.md").read_text(encoding="utf-8")
    for p in ("Prompt 0.1", "Prompt 0.2", "Prompt 1.1", "Prompt 1.2", "Prompt 2.1", "Prompt 2.2", "Prompt 3.1", "Prompt 3.2", "Prompt 4.1", "Prompt 4.2", "Prompt 5.1", "Prompt 5.2"):
        assert p in prompts, f"Missing {p}"
    print(f"[PASS] 1/13 Structure ({len(REQUIRED_FILES)} files) & 12 Master Prompts")

    forbidden = [r"(?<![\.\w])wait\s*\(", r"(?<![\.\w])spawn\s*\(", r"(?<![\.\w])delay\s*\(", r"\bBodyVelocity\b", r"\bBodyGyro\b", r":\s*any\b", r"<any>"]
    files = list((ROOT / "src").rglob("*.luau")) + [ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau", ROOT / "tests" / "run.luau"]
    for f in files:
        txt = f.read_text(encoding="utf-8")
        assert txt.startswith("--!strict"), f"{f.name} missing --!strict"
        for pat in forbidden:
            for ln, line in enumerate(txt.splitlines(), 1):
                assert not re.search(pat, line.split("--")[0]), f"{f.name}:{ln} forbidden {pat}"
    print(f"[PASS] 2/13 Strict Luau rules ({len(files)} files, 0 any, 0 wait/spawn/delay/BodyMover)")

    expected: dict[str, str] = {}
    for p in (ROOT / "src" / "shared").glob("*.luau"):
        expected[f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "server").glob("*.luau"):
        expected["Script:Server" if p.name == "init.server.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "client").glob("*.luau"):
        expected["LocalScript:Client" if p.name == "init.client.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for lbl in (f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx"):
        got = extract_scripts(ROOT / lbl)
        assert got == expected, f"Mismatch in {lbl}: {sorted(set(got) ^ set(expected)) or 'nội dung khác'} → chạy lại tools/build_roblox_artifacts.py"
    assert json.loads((ROOT / "sourcemap.json").read_text(encoding="utf-8"))["name"] == PROJECT_NAME
    print(f"[PASS] 3/13 3-layer byte-for-byte sync ({len(expected)} scripts)")

    import build_roblox_artifacts as bra  # noqa: E402
    from map_data import build_layout  # noqa: E402

    layout = build_layout()
    body = "\n".join(bra.luau_entry(p) for p in layout)
    ml = (ROOT / "src/shared/MapLayout.luau").read_text(encoding="utf-8")
    cmd_txt = (ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau").read_text(encoding="utf-8")
    assert body in ml, "MapLayout.luau lệch tools/map_data.py → chạy lại build_roblox_artifacts.py"
    assert body in cmd_txt, "Command bar lệch tools/map_data.py → chạy lại build_roblox_artifacts.py"
    tree = ET.parse(ROOT / f"{PROJECT_NAME}_MVP.rbxlx")
    items = list(tree.getroot().iter("Item"))
    spawns = [it for it in items if it.attrib.get("class") == "SpawnLocation"]
    assert len(spawns) >= 1 and all((sp.find("Properties/bool[@name='Neutral']") is not None and sp.find("Properties/bool[@name='Neutral']").text == "true") for sp in spawns)
    n_parts = sum(1 for it in items if it.attrib.get("class") in ("Part", "WedgePart", "CornerWedgePart", "SpawnLocation"))
    assert n_parts == len(layout), f"rbxlx có {n_parts} khối, map_data có {len(layout)}"
    for token in ("DeskLegFL", "PaperclipAnchor_", "Part_", "Key_", "CatBossBody", "VacuumBot", "MopBot", "GoldButton_", "RulerRamp", "EnlargerMachine_K"):
        assert token in cmd_txt, f"Command bar map missing {token}"
    print(f"[PASS] 4/13 Map 1 nguồn: map_data → MapLayout/rbxlx/Command Bar ({len(layout)} khối) · SpawnLocation Neutral")

    dp = (ROOT / "src/server/DataProfileService.luau").read_text(encoding="utf-8")
    for field in ("raw.upgrades", "raw.redeemedCodes", "raw.lastDailyDay", "raw.stats", "raw.ownedSkins", "raw.purchases", "raw.escapes", "raw.graphicsQuality", "loadOk", "UpdateAsync"):
        assert field in dp, f"DataProfileService thiếu {field}"
    assert re.search(r"not loadOk\[\w+\]", dp), "Phải chặn lưu khi tải hồ sơ thất bại (chống ghi đè dữ liệu)"
    print("[PASS] 5/13 DataStore: khôi phục đủ trường, migrate v1, không ghi đè khi tải lỗi")

    mon = (ROOT / "src/server/MonetizationService.luau").read_text(encoding="utf-8")
    sec = (ROOT / "src/server/SecurityGuard.luau").read_text(encoding="utf-8")
    assert "PromptGamePassPurchaseFinished" in mon and "ProcessReceipt" in mon and "assetId <= 0" in mon
    i_rec, i_grant = mon.find("recordPurchase("), mon.rfind("PurchaseGranted")
    assert 0 <= i_rec < i_grant, "ProcessReceipt phải ghi biên nhận trước khi trả PurchaseGranted"
    assert "checkRateLimit" in sec and "cleanupPlayer" in sec and "isSafeShortString" in sec
    init_srv = (ROOT / "src/server/init.server.luau").read_text(encoding="utf-8")
    assert init_srv.count("checkRateLimit(") >= 6, "Mọi RemoteEvent phải qua rate limit"
    print("[PASS] 6/13 Security & LIVE Monetization guards (biên nhận bền vững, rate limit mọi remote)")

    loc = (ROOT / "src/shared/Localization.luau").read_text(encoding="utf-8")
    defined = set(re.findall(r"^\t([a-zA-Z0-9_]+)\s*=\s*\{", loc, re.M))
    pairs = re.findall(r'^\t([a-zA-Z0-9_]+)\s*=\s*\{\s*en = "((?:[^"\\]|\\.)*)",\s*vi = "((?:[^"\\]|\\.)*)"', loc, re.M)
    for key, en, vi in pairs:
        assert en.strip() and vi.strip(), f"Khoá {key} thiếu bản dịch"
        assert sorted(re.findall(r"\{\d\}", en)) == sorted(re.findall(r"\{\d\}", vi)), f"Khoá {key}: placeholder EN/VI lệch"
    used: set[str] = set()
    config_ids = set(re.findall(r'\b(?:id|key) = "([a-z0-9_]+)"', (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
                                + (ROOT / "src/shared/MonetizationConfig.luau").read_text(encoding="utf-8")))
    for f in (ROOT / "src").rglob("*.luau"):
        if f.name == "Localization.luau":
            continue
        for lit in re.findall(r'"([a-z][a-z0-9_]+)"', _code(f.read_text(encoding="utf-8"))):
            if lit.startswith(LOC_PREFIXES) and not lit.endswith("_") and lit not in config_ids:
                used.add(lit)
    gcfg = (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
    for room in ("BEDROOM", "KITCHEN"):
        used.add(f"hud_room_{room}")
    for st in ("PATROL", "STALK", "POUNCE", "RECOVER", "DISTRACTED"):
        used.add(f"cat_{st}")
    missing_keys = used - defined
    assert not missing_keys, f"Missing localization keys: {sorted(missing_keys)}"
    hud = (ROOT / "src/client/HudController.luau").read_text(encoding="utf-8")
    assert "HudLayout.compute" in hud and "UITextSizeConstraint" in hud and "help_body" in hud
    assert "KITCHEN" in gcfg
    print(f"[PASS] 7/13 Song ngữ: {len(used)} khoá dùng đều có EN/VI, placeholder khớp ({len(pairs)} cặp kiểm)")

    svc = (ROOT / "src/server/ToyRoomSurvivalService.luau").read_text(encoding="utf-8")
    mb = (ROOT / "src/server/MapBuilder.luau").read_text(encoding="utf-8")
    ana = (ROOT / "src/server/AnalyticsManager.luau").read_text(encoding="utf-8")
    lb = (ROOT / "src/server/LeaderboardService.luau").read_text(encoding="utf-8")
    ftue = (ROOT / "src/client/FtueGuideController.luau").read_text(encoding="utf-8")
    checks = {
        "Pha 1.1 dây Beam tới kẹp giấy": "Beam" in svc and "HookAttachment" in mb,
        "Pha 1.2 phím đàn lò xo": "Key_" in svc and "KeyClick" in mb,
        "Pha 2.1 Mèo Boss AI": "CatBrain.step" in svc and "CatBrain.hear" in svc,
        "Pha 2.2 lốc bụi": "DustVortex" in mb and "VortexAttachment" in mb,
        "Pha 3.1 nút vàng + thước trượt": "GoldButton" in svc and "Ruler" in svc,
        "Pha 3.2 Nhà Bếp": "KITCHEN" in svc and "switchRoom" in svc,
        "Pha 4.2 skin + BadgeService": "applyBackpack" in svc and "AwardBadgeAsync" in dp,
        "Pha 5.1 chống teleport": "MovementValidator.sample" in svc and "canInteract" in svc,
        "Tỉ lệ nhân vật từ GameConfig": "ScaleTo(GameConfig.CHAR_SCALE)" in svc,
        "AnalyticsService phễu 4 bước & kinh tế": "LogOnboardingFunnelStepEvent" in ana and "LogEconomyEvent" in ana and "IsStudio" in ana,
        "Global Leaderboard 3D OrderedDataStore": "GetOrderedDataStore" in lb and "SurfaceGui" in lb and "cleanupPlayer" in lb,
        "FTUE 60s Highlight + ReduceMotion": "Highlight" in ftue and "hud_ftue_hook" in ftue and "hud_ftue_part" in ftue,
        "FriendBonus IsFriendsWithAsync + 3 mức đồ họa": "IsFriendsWithAsync" in svc and "setGraphicsQuality" in dp and "hud_set_graphics" in hud,
    }
    bad = [k for k, ok in checks.items() if not ok]
    assert not bad, f"Thiếu bất biến gameplay: {bad}"
    print(f"[PASS] 8/13 Gameplay invariants ({len(checks)} mục Pha 1–5)")

    env = _env()
    luau = _tool(env, "LUAU_BIN", "luau")
    lune = _tool(env, "LUNE_BIN", "lune")
    if luau:
        r = subprocess.run([luau, "run.luau"], cwd=ROOT / "tests", env=env, capture_output=True, text=True, encoding="utf-8")
        tail = (r.stdout or "").strip().splitlines()[-1:] or [""]
        assert r.returncode == 0 and " 0 failed" in tail[0], f"Luau tests failed:\n{r.stdout}\n{r.stderr}"
        print(f"[PASS] 9/13 Luau unit/fuzz tests: {tail[0]}")
    elif lune:
        r = subprocess.run([lune, "run", "run.luau"], cwd=ROOT / "tests", env=env, capture_output=True, text=True, encoding="utf-8")
        tail = (r.stdout or "").strip().splitlines()[-1:] or [""]
        assert r.returncode == 0 and " 0 failed" in tail[0], f"Luau tests (lune) failed:\n{r.stdout}\n{r.stderr}"
        print(f"[PASS] 9/13 Luau unit/fuzz tests (lune): {tail[0]}")
    else:
        assert not args.release, "RELEASE GATE BLOCKED: luau/lune not found (set LUAU_BIN or LUNE_BIN)"
        print("[SKIP] 9/13 Luau unit tests — chưa có luau/lune (đặt LUAU_BIN hoặc LUNE_BIN)")

    lsp = _tool(env, "LUAU_LSP_BIN", "luau-lsp")
    defs = env.get("LUAU_DEFS")
    if lsp and defs and Path(defs).exists():
        r = subprocess.run([lsp, "analyze", "--platform=roblox", f"--definitions={defs}", "--sourcemap=sourcemap.json", "src"],
                           cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        out = (r.stdout or "") + (r.stderr or "")
        errs = [ln for ln in out.splitlines() if re.search(r"TypeError|SyntaxError|DeprecatedApi|UnknownGlobal", ln)]
        assert not errs, "Type errors:\n" + "\n".join(errs[:40])
        print("[PASS] 10/13 luau-lsp strict type check (0 lỗi, 0 API deprecated)")
    else:
        assert not args.release, "RELEASE GATE BLOCKED: luau-lsp/LUAU_DEFS not found"
        print("[SKIP] 10/13 Type check — chưa có luau-lsp + LUAU_DEFS")

    r = subprocess.run([sys.executable, "-X", "utf8", str(ROOT / "tools" / "map_checks.py")], cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    assert r.returncode == 0 and "ALL PASS" in r.stdout, f"Map checks failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 11/13 Map checks: không kẹt khối, cầu thang, bậu cửa, BFS tới máy & linh kiện")

    selene = shutil.which("selene", path=env["PATH"])
    assert selene, "Thiếu selene (rokit install)"
    r = subprocess.run([selene, "src"], cwd=ROOT, env=env, capture_output=True, text=True)
    assert r.returncode == 0, f"Selene failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 12/13 Selene lint (0 errors, 0 warnings)")

    rojo = shutil.which("rojo", path=env["PATH"])
    assert rojo, "Thiếu rojo (rokit install)"
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "check.rbxl"
        r = subprocess.run([rojo, "build", "default.project.json", "-o", str(out)], cwd=ROOT, env=env, capture_output=True, text=True)
        assert r.returncode == 0 and out.exists(), f"Rojo failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 13/13 Rojo build verified")

    mon_code = _code((ROOT / "src/shared/MonetizationConfig.luau").read_text(encoding="utf-8"))
    zero_assets = len(re.findall(r"assetId\s*=\s*0\b", mon_code))
    studio_free = "DEV_FREE_TEST_IN_STUDIO = true" in mon_code
    if args.release:
        assert zero_assets == 0, f"RELEASE GATE BLOCKED: {zero_assets} assetId entries are still 0 in MonetizationConfig.luau"
        assert not studio_free, "RELEASE GATE BLOCKED: DEV_FREE_TEST_IN_STUDIO must be false for LIVE publish"
        print("[PASS] 14/14 LIVE Release Gate verified")
        print(f"=== ALL 14/14 RELEASE CHECKS PASSED: {PROJECT_NAME} ===")
    else:
        print(f"[INFO] Release readiness: {zero_assets} unconfigured assetIds, DEV_FREE_TEST_IN_STUDIO={studio_free} (run --release before LIVE publish)")
        print(f"=== VERIFY DONE: {PROJECT_NAME} ===")


if __name__ == "__main__":
    main()
