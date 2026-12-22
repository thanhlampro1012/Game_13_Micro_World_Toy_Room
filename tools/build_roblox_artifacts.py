#!/usr/bin/env python3
"""Biên dịch đồng bộ 3 lớp chuẩn Rojo 7.4.4 cho Game 13: Micro-World: Toy Room."""
from __future__ import annotations

import json
from pathlib import Path
from xml.sax.saxutils import escape

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = PROJECT_ROOT / "src"
PROJECT_NAME = "Game_13_Micro_World_Toy_Room"
RBXLX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_MVP.rbxlx"
RBXMX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_Package.rbxmx"
SOURCEMAP_OUT = PROJECT_ROOT / "sourcemap.json"


class RefGen:
    def __init__(self) -> None:
        self._n = 0

    def next(self) -> str:
        self._n += 1
        return f"RBX13{self._n:05d}"


def cdata(raw: str) -> str:
    return f"<![CDATA[{raw.replace(']]>', ']]]]><![CDATA[>')}]]>"


def rgb_f(r: int, g: int, b: int) -> tuple[float, float, float]:
    return (round(r / 255.0, 6), round(g / 255.0, 6), round(b / 255.0, 6))


MAT = {"Plastic": 256, "SmoothPlastic": 272, "Neon": 288, "Wood": 512, "WoodPlanks": 528, "Marble": 784, "Metal": 1088, "Fabric": 1312}


def part_xml(ref: RefGen, cls: str, name: str, size: tuple[float, float, float], pos: tuple[float, float, float], rgb: tuple[int, int, int], mat: str = "SmoothPlastic", collide: bool = True, transp: float = 0.0, shape: int | None = None) -> str:
    cr, cg, cb = rgb_f(*rgb)
    st = f'\n        <token name="shape">{shape}</token>' if shape is not None else ""
    spawn_tags = '\n        <bool name="Neutral">true</bool><bool name="Enabled">true</bool>' if cls == "SpawnLocation" else ""
    return f"""    <Item class="{cls}" referent="{ref.next()}">
      <Properties>
        <string name="Name">{escape(name)}</string>
        <bool name="Anchored">true</bool><bool name="CanCollide">{'true' if collide else 'false'}</bool>
        <float name="Transparency">{transp:.3f}</float><token name="Material">{MAT.get(mat, 272)}</token>{st}{spawn_tags}
        <token name="TopSurface">0</token><token name="BottomSurface">0</token>
        <Color3 name="Color"><R>{cr}</R><G>{cg}</G><B>{cb}</B></Color3>
        <Vector3 name="size"><X>{size[0]:.3f}</X><Y>{size[1]:.3f}</Y><Z>{size[2]:.3f}</Z></Vector3>
        <CoordinateFrame name="CFrame"><X>{pos[0]:.3f}</X><Y>{pos[1]:.3f}</Y><Z>{pos[2]:.3f}</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
      </Properties>
    </Item>
"""


def script_xml(ref: RefGen, cls: str, name: str, src: str, children: str = "") -> str:
    return f"""    <Item class="{cls}" referent="{ref.next()}"><Properties><string name="Name">{escape(name)}</string><ProtectedString name="Source">{cdata(src)}</ProtectedString></Properties>\n{children}    </Item>\n"""


def build_map(ref: RefGen) -> str:
    parts = [
        part_xml(ref, "Part", "BedroomRug", (120, 1, 120), (0, -0.5, 0), (254, 243, 199), "Fabric"),
        part_xml(ref, "Part", "WallNorth", (120, 62, 2), (0, 31, -60), (186, 230, 253), "SmoothPlastic"),
        part_xml(ref, "Part", "WallSouth", (120, 62, 2), (0, 31, 60), (254, 226, 226), "SmoothPlastic"),
        part_xml(ref, "Part", "WallWest", (2, 62, 120), (-60, 31, 0), (254, 249, 195), "SmoothPlastic"),
        part_xml(ref, "Part", "WallEast", (2, 62, 120), (60, 31, 0), (220, 252, 231), "SmoothPlastic"),
        part_xml(ref, "Part", "GiantDeskTop", (88, 3, 44), (0, 24.5, -24), (180, 118, 66), "WoodPlanks"),
        part_xml(ref, "Part", "DeskLegFL", (5, 24, 5), (-38, 12, -8), (140, 88, 46), "Wood"),
        part_xml(ref, "Part", "DeskLegFR", (5, 24, 5), (38, 12, -8), (140, 88, 46), "Wood"),
        part_xml(ref, "Part", "DeskLegBL", (5, 24, 5), (-38, 12, -40), (140, 88, 46), "Wood"),
        part_xml(ref, "Part", "DeskLegBR", (5, 24, 5), (38, 12, -40), (140, 88, 46), "Wood"),
        part_xml(ref, "Part", "GiantKeyboard", (28, 2.2, 10), (-10, 27.1, -18), (30, 41, 59), "Plastic"),
        part_xml(ref, "Part", "GiantCoffeeMug", (10, 11, 10), (28, 31.5, -16), (248, 250, 252), "SmoothPlastic"),
        part_xml(ref, "Part", "BookStep_1", (16, 4, 12), (-18, 2, 14), (239, 68, 68), "SmoothPlastic"),
        part_xml(ref, "Part", "BookStep_2", (15, 4, 12), (-18, 6, 8), (59, 130, 246), "SmoothPlastic"),
        part_xml(ref, "Part", "BookStep_3", (14, 4, 12), (-18, 10, 2), (34, 197, 94), "SmoothPlastic"),
        part_xml(ref, "Part", "BookStep_4", (14, 4, 12), (-18, 14, -4), (245, 158, 11), "SmoothPlastic"),
        part_xml(ref, "Part", "BookStep_5", (14, 6, 12), (-18, 19, -8), (168, 85, 247), "SmoothPlastic"),
        part_xml(ref, "Part", "GiantBedPillow", (26, 10, 24), (36, 5, 16), (147, 197, 253), "Fabric"),
        part_xml(ref, "Part", "WindowSill", (44, 3, 14), (0, 40.5, -52), (226, 232, 240), "Marble"),
        part_xml(ref, "Part", "EnlargerMachine", (10, 6, 8), (0, 43.5, -52), (56, 189, 248), "Neon", False, 0.2),
        part_xml(ref, "Part", "CatBossBody", (12, 10, 18), (22, 5, 42), (249, 115, 22), "Fabric", False),
        part_xml(ref, "Part", "CatBossHead", (9, 8, 8), (22, 9, 32), (251, 146, 60), "Fabric", False),
        part_xml(ref, "Part", "VacuumBot", (11, 4, 11), (-28, 2, 34), (71, 85, 105), "Metal", False),
        part_xml(ref, "Part", "VacuumWarningRing", (18, 0.4, 18), (-28, 0.25, 34), (239, 68, 68), "Neon", False, 0.6),
        part_xml(ref, "SpawnLocation", "ToyRoomSpawn", (8, 1, 8), (0, 0.5, 32), (34, 197, 94), "SmoothPlastic"),
    ]
    for idx, apos in enumerate(((-22, 29, 4), (22, 29, 4), (-24, 30, -24), (24, 30, -24), (0, 38, -36), (0, 46, -50)), 1):
        parts.append(part_xml(ref, "Part", f"PaperclipAnchor_{idx}", (2.8, 2.8, 2.8), apos, (250, 204, 21), "Neon", False, 0.0, 0))
    for pid, ppos, pcol in (
        ("battery", (-32, 3.5, 22), (250, 204, 21)),
        ("button", (36, 12.5, 16), (249, 115, 22)),
        ("copper_coil", (-28, 28.5, -20), (56, 189, 248)),
        ("prism", (26, 28.5, -22), (168, 85, 247)),
    ):
        parts.append(part_xml(ref, "Part", f"Part_{pid}", (3.5, 3.5, 3.5), ppos, pcol, "Neon", False, 0.0, 0))
    return f"""    <Item class="Folder" referent="{ref.next()}"><Properties><string name="Name">ToyRoomMap</string></Properties>\n{''.join(parts)}    </Item>\n"""


def code_sections(ref: RefGen) -> tuple[str, str, str]:
    sh_items = "".join(script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8")) for p in sorted((SRC_DIR / "shared").glob("*.luau")))
    sh = f"""    <Item class="Folder" referent="{ref.next()}"><Properties><string name="Name">Shared</string></Properties>\n{sh_items}    </Item>\n"""
    sv_init = (SRC_DIR / "server" / "init.server.luau").read_text(encoding="utf-8")
    sv_ch = "".join(script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8")) for p in sorted((SRC_DIR / "server").glob("*.luau")) if p.name != "init.server.luau")
    sv = script_xml(ref, "Script", "Server", sv_init, sv_ch)
    cl_init = (SRC_DIR / "client" / "init.client.luau").read_text(encoding="utf-8")
    cl_ch = "".join(script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8")) for p in sorted((SRC_DIR / "client").glob("*.luau")) if p.name != "init.client.luau")
    cl = script_xml(ref, "LocalScript", "Client", cl_init, cl_ch)
    return sh, sv, cl


def main() -> None:
    r1 = RefGen()
    map_xml = build_map(r1)
    sh1, sv1, cl1 = code_sections(r1)
    RBXLX_OUT.write_text(f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External><External>nil</External>
  <Item class="Workspace" referent="{r1.next()}"><Properties><string name="Name">Workspace</string><float name="Gravity">196.2</float></Properties>\n{map_xml}  </Item>
  <Item class="Lighting" referent="{r1.next()}"><Properties><string name="Name">Lighting</string><float name="Brightness">2.8</float><float name="ClockTime">11.5</float></Properties></Item>
  <Item class="ReplicatedStorage" referent="{r1.next()}"><Properties><string name="Name">ReplicatedStorage</string></Properties>\n{sh1}  </Item>
  <Item class="ServerScriptService" referent="{r1.next()}"><Properties><string name="Name">ServerScriptService</string></Properties>\n{sv1}  </Item>
  <Item class="StarterPlayer" referent="{r1.next()}"><Properties><string name="Name">StarterPlayer</string></Properties><Item class="StarterPlayerScripts" referent="{r1.next()}"><Properties><string name="Name">StarterPlayerScripts</string></Properties>\n{cl1}    </Item></Item>
</roblox>\n""", encoding="utf-8")

    r2 = RefGen()
    sh2, sv2, cl2 = code_sections(r2)
    RBXMX_OUT.write_text(f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External><External>nil</External>
  <Item class="Folder" referent="{r2.next()}"><Properties><string name="Name">{PROJECT_NAME}_Package</string></Properties>\n{sh2}{sv2}{cl2}  </Item>
</roblox>\n""", encoding="utf-8")

    SOURCEMAP_OUT.write_text(json.dumps({
        "name": PROJECT_NAME,
        "className": "DataModel",
        "children": [
            {"name": "ReplicatedStorage", "className": "ReplicatedStorage", "children": [{"name": "Shared", "className": "Folder", "filePaths": ["src/shared"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/shared/{p.name}"]} for p in sorted((SRC_DIR / "shared").glob("*.luau"))]}]},
            {"name": "ServerScriptService", "className": "ServerScriptService", "children": [{"name": "Server", "className": "Script", "filePaths": ["src/server", "src/server/init.server.luau"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/server/{p.name}"]} for p in sorted((SRC_DIR / "server").glob("*.luau")) if p.name != "init.server.luau"]}]},
            {"name": "StarterPlayer", "className": "StarterPlayer", "children": [{"name": "StarterPlayerScripts", "className": "StarterPlayerScripts", "children": [{"name": "Client", "className": "LocalScript", "filePaths": ["src/client", "src/client/init.client.luau"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/client/{p.name}"]} for p in sorted((SRC_DIR / "client").glob("*.luau")) if p.name != "init.client.luau"]}]}]},
        ],
    }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[OK] Built {RBXLX_OUT.name} ({RBXLX_OUT.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
