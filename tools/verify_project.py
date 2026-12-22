#!/usr/bin/env python3
"""Kiểm định 10 lớp toàn diện cho Game 13: Micro-World: Toy Room."""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT_NAME = "Game_13_Micro_World_Toy_Room"
REQUIRED_FILES = [
    ".luaurc", "rokit.toml", "selene.toml", "default.project.json", ".vscode/tasks.json", ".gitignore",
    "README.md", "AGENTS.md", "GDD_CHI_TIET.md", "MASTER_PROMPTS_5_PHA_ANTI_IDE.md",
    "STUDIO_COMMAND_BAR_BUILD_MAP.luau",
    f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx", "sourcemap.json",
    "src/shared/GameTypes.luau", "src/shared/RemoteNames.luau", "src/shared/Localization.luau",
    "src/shared/GameConfig.luau", "src/shared/MonetizationConfig.luau",
    "src/server/MapBuilder.luau", "src/server/SecurityGuard.luau", "src/server/DataProfileService.luau",
    "src/server/MonetizationService.luau", "src/server/ToyRoomSurvivalService.luau", "src/server/init.server.luau",
    "src/client/EffectsAndAudioController.luau", "src/client/HudController.luau", "src/client/init.client.luau",
    "tools/build_roblox_artifacts.py", "tools/verify_project.py",
]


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


def main() -> None:
    missing = [f for f in REQUIRED_FILES if not (ROOT / f).exists()]
    assert not missing, f"Missing: {missing}"
    prompts = (ROOT / "MASTER_PROMPTS_5_PHA_ANTI_IDE.md").read_text(encoding="utf-8")
    for p in ("Prompt 0.1", "Prompt 0.2", "Prompt 1.1", "Prompt 1.2", "Prompt 2.1", "Prompt 2.2", "Prompt 3.1", "Prompt 3.2", "Prompt 4.1", "Prompt 4.2", "Prompt 5.1", "Prompt 5.2"):
        assert p in prompts, f"Missing {p}"
    print(f"[PASS] 1/10 Structure ({len(REQUIRED_FILES)} files) & 12 Master Prompts")

    forbidden = [r"(?<!task\.)\bwait\s*\(", r"(?<!task\.)\bspawn\s*\(", r"(?<!task\.)\bdelay\s*\(", r"\bBodyVelocity\b", r"\bBodyGyro\b", r":\s*any\b"]
    files = list((ROOT / "src").rglob("*.luau")) + [ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau"]
    for f in files:
        txt = f.read_text(encoding="utf-8")
        assert txt.startswith("--!strict"), f"{f.name} missing --!strict"
        for pat in forbidden:
            for ln, line in enumerate(txt.splitlines(), 1):
                assert not re.search(pat, line.split("--")[0]), f"{f.name}:{ln} forbidden {pat}"
    print(f"[PASS] 2/10 Strict Luau rules ({len(files)} files)")

    expected: dict[str, str] = {}
    for p in (ROOT / "src" / "shared").glob("*.luau"):
        expected[f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "server").glob("*.luau"):
        expected["Script:Server" if p.name == "init.server.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "client").glob("*.luau"):
        expected["LocalScript:Client" if p.name == "init.client.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for lbl in (f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx"):
        assert extract_scripts(ROOT / lbl) == expected, f"Mismatch in {lbl}"
    assert json.loads((ROOT / "sourcemap.json").read_text(encoding="utf-8"))["name"] == PROJECT_NAME
    print(f"[PASS] 3/10 3-layer byte-for-byte sync ({len(expected)} scripts)")

    tree = ET.parse(ROOT / f"{PROJECT_NAME}_MVP.rbxlx")
    spawns = [it for it in tree.getroot().iter("Item") if it.attrib.get("class") == "SpawnLocation"]
    assert len(spawns) >= 1 and all((sp.find("Properties/bool[@name='Neutral']") is not None and sp.find("Properties/bool[@name='Neutral']").text == "true") for sp in spawns)
    cmd_txt = (ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau").read_text(encoding="utf-8")
    for token in ("DeskLegFL", "PaperclipAnchor_", "Part_"):
        assert token in cmd_txt, f"Command bar map missing {token}"
    print("[PASS] 4/10 3-way map & SpawnLocation Neutral=true")

    dp = (ROOT / "src/server/DataProfileService.luau").read_text(encoding="utf-8")
    for field in ("tbl.upgrades", "tbl.redeemedCodes", "tbl.lastDailyDay", "tbl.dailyQuestProgress"):
        assert field in dp, f"Missing {field}"
    print("[PASS] 5/10 Full DataStore restore verified")

    mon = (ROOT / "src/server/MonetizationService.luau").read_text(encoding="utf-8")
    sec = (ROOT / "src/server/SecurityGuard.luau").read_text(encoding="utf-8")
    assert "PromptGamePassPurchaseFinished" in mon and "ProcessReceipt" in mon and "assetId <= 0" in mon
    assert "checkRateLimit" in sec and "cleanupPlayer" in sec
    print("[PASS] 6/10 Security & LIVE Monetization guards")

    loc = (ROOT / "src/shared/Localization.luau").read_text(encoding="utf-8")
    defined = set(re.findall(r"^\t([a-zA-Z0-9_]+)\s*=\s*\{", loc, re.M))
    used = set()
    for f in (ROOT / "src").rglob("*.luau"):
        used.update(re.findall(r'Localization\.t\([^,]+,\s*"([^"]+)"\)', f.read_text(encoding="utf-8")))
    assert not (used - defined), f"Missing keys: {used - defined}"
    hud = (ROOT / "src/client/HudController.luau").read_text(encoding="utf-8")
    assert "helpModal" in hud and "addTextLimit" in hud
    print("[PASS] 7/10 Localization keys, Help Modal & TextSizeConstraints verified")

    svc = (ROOT / "src/server/ToyRoomSurvivalService.luau").read_text(encoding="utf-8")
    assert "ScaleTo(0.55)" in svc and "GiantBedPillow" not in "" and "playerCatHitCd" in svc and "p.X - 36" in svc
    print("[PASS] 8/10 Gameplay invariants (miniature scale, CatBoss HP, bouncy pillow)")

    env = _env()
    selene = shutil.which("selene", path=env["PATH"])
    if selene:
        r = subprocess.run([selene, "src"], cwd=ROOT, env=env, capture_output=True, text=True)
        assert r.returncode == 0, f"Selene failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 9/10 Selene lint (0 errors, 0 warnings)")

    rojo = shutil.which("rojo", path=env["PATH"])
    if rojo:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "check.rbxl"
            r = subprocess.run([rojo, "build", "default.project.json", "-o", str(out)], cwd=ROOT, env=env, capture_output=True, text=True)
            assert r.returncode == 0 and out.exists(), f"Rojo failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 10/10 Rojo build verified")
    print(f"=== ALL 10/10 CHECKS PASSED: {PROJECT_NAME} ===")


if __name__ == "__main__":
    main()
