#!/usr/bin/env python3
"""Biên dịch đồng bộ 3 lớp chuẩn Rojo 7.4.4 cho Game 13: Micro-World: Toy Room.

Nguồn map duy nhất: tools/map_data.py → sinh
  - src/shared/MapLayout.luau (dữ liệu để MapBuilder dựng khi chạy bằng Rojo)
  - Workspace.ToyRoomMap trong *_MVP.rbxlx
  - STUDIO_COMMAND_BAR_BUILD_MAP.luau
rồi đóng gói toàn bộ mã nguồn src/ vào .rbxlx / .rbxmx và sourcemap.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path
from xml.sax.saxutils import escape

sys.path.insert(0, str(Path(__file__).resolve().parent))
from map_data import P, build_layout, rot_matrix  # noqa: E402

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = PROJECT_ROOT / "src"
PROJECT_NAME = "Game_13_Micro_World_Toy_Room"
RBXLX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_MVP.rbxlx"
RBXMX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_Package.rbxmx"
SOURCEMAP_OUT = PROJECT_ROOT / "sourcemap.json"
MAPLAYOUT_OUT = SRC_DIR / "shared" / "MapLayout.luau"
COMMAND_BAR_OUT = PROJECT_ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau"

MAT = {
    "Plastic": 256, "SmoothPlastic": 272, "Neon": 288, "Wood": 512, "WoodPlanks": 528, "Marble": 784, "Slate": 800,
    "Concrete": 816, "Granite": 832, "Brick": 848, "Foil": 1072, "DiamondPlate": 1056, "Metal": 1088, "Fabric": 1312,
    "Ice": 1536, "Glass": 1568, "Cardboard": 2304, "Carpet": 2305, "CeramicTiles": 2306, "Leather": 2309,
    "Plaster": 2310, "Rubber": 2311,
}
SHAPE = {"Ball": 0, "Block": 1, "Cylinder": 2}


class RefGen:
    def __init__(self) -> None:
        self._n = 0

    def next(self) -> str:
        self._n += 1
        return f"RBX13{self._n:05d}"


def cdata(raw: str) -> str:
    return f"<![CDATA[{raw.replace(']]>', ']]]]><![CDATA[>')}]]>"


def num(v: float) -> str:
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


# ---------------------------------------------------------------------------
# 1) MapLayout.luau + Command Bar
# ---------------------------------------------------------------------------
def luau_entry(p: P) -> str:
    def t3(v: tuple[float, ...]) -> str:
        return "{ " + ", ".join(num(x) for x in v) + " }"

    return (
        f'\t{{ n = "{p.name}", c = "{p.cls}", g = "{p.group}", s = {t3(p.size)}, p = {t3(p.pos)}, r = {t3(p.rot)}, '
        f'col = {t3(p.color)}, m = "{p.mat}", sh = "{p.shape}", cc = {"true" if p.collide else "false"}, t = {num(p.transp)}, pr = {"true" if p.primary else "false"} }},'
    )


ENTRY_TYPE = "export type Entry = {\n\tn: string,\n\tc: string,\n\tg: string,\n\ts: { number },\n\tp: { number },\n\tr: { number },\n\tcol: { number },\n\tm: string,\n\tsh: string,\n\tcc: boolean,\n\tt: number,\n\tpr: boolean,\n}\n"

BUILDER_LUAU = '''local MATERIALS: { [string]: Enum.Material } = {
	Plastic = Enum.Material.Plastic,
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Wood = Enum.Material.Wood,
	WoodPlanks = Enum.Material.WoodPlanks,
	Marble = Enum.Material.Marble,
	Slate = Enum.Material.Slate,
	Concrete = Enum.Material.Concrete,
	Granite = Enum.Material.Granite,
	Brick = Enum.Material.Brick,
	Foil = Enum.Material.Foil,
	DiamondPlate = Enum.Material.DiamondPlate,
	Metal = Enum.Material.Metal,
	Fabric = Enum.Material.Fabric,
	Ice = Enum.Material.Ice,
	Glass = Enum.Material.Glass,
	Cardboard = Enum.Material.Cardboard,
	Carpet = Enum.Material.Carpet,
	CeramicTiles = Enum.Material.CeramicTiles,
	Leather = Enum.Material.Leather,
	Plaster = Enum.Material.Plaster,
	Rubber = Enum.Material.Rubber,
}

local SHAPES: { [string]: Enum.PartType } = {
	Ball = Enum.PartType.Ball,
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
}

local function groupFor(root: Instance, path: string): Instance
	if path == "" then
		return root
	end
	local cur: Instance = root
	for seg in string.gmatch(path, "[^/]+") do
		local isModel = string.sub(seg, 1, 1) == "@"
		local name = if isModel then string.sub(seg, 2) else seg
		local nextInst = cur:FindFirstChild(name)
		if not nextInst then
			local created: Instance = if isModel then Instance.new("Model") else Instance.new("Folder")
			created.Name = name
			created.Parent = cur
			nextInst = created
		end
		cur = nextInst :: Instance
	end
	return cur
end

local function buildEntries(root: Instance, entries: { Entry })
	for _, e in ipairs(entries) do
		local parent = groupFor(root, e.g)
		local part: Part = if e.c == "SpawnLocation" then Instance.new("SpawnLocation") else Instance.new("Part")
		part.Name = e.n
		part.Anchored = true
		part.CanCollide = e.cc
		part.CanTouch = e.cc
		part.CanQuery = e.cc or string.sub(e.n, 1, 5) == "Zone_"
		part.Transparency = e.t
		part.Material = MATERIALS[e.m] or Enum.Material.SmoothPlastic
		part.Shape = SHAPES[e.sh] or Enum.PartType.Block
		part.Color = Color3.fromRGB(e.col[1], e.col[2], e.col[3])
		part.Size = Vector3.new(e.s[1], e.s[2], e.s[3])
		part.CFrame = CFrame.new(e.p[1], e.p[2], e.p[3]) * CFrame.Angles(math.rad(e.r[1]), math.rad(e.r[2]), math.rad(e.r[3]))
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if part:IsA("SpawnLocation") then
			part.Neutral = true
			part.Enabled = true
		end
		part.Parent = parent
		if e.pr and parent:IsA("Model") then
			parent.PrimaryPart = part
		end
	end
end
'''


def write_map_layout(layout: list[P]) -> str:
    body = "\n".join(luau_entry(p) for p in layout)
    txt = (
        "--!strict\n"
        "-- src/shared/MapLayout.luau\n"
        "-- TỰ SINH bởi tools/build_roblox_artifacts.py từ tools/map_data.py — KHÔNG SỬA TAY.\n"
        f"-- {len(layout)} khối: Phòng Ngủ, Nhà Bếp, vùng gameplay, Mèo Boss, Máy Hút Bụi, Robot Lau Nhà.\n\n"
        f"{ENTRY_TYPE}\n"
        "local MapLayout: { Entry } = {\n"
        f"{body}\n"
        "}\n\n"
        "return MapLayout\n"
    )
    MAPLAYOUT_OUT.write_text(txt, encoding="utf-8", newline="\n")
    return txt


def write_command_bar(layout: list[P]) -> None:
    body = "\n".join(luau_entry(p) for p in layout)
    txt = (
        "--!strict\n"
        "-- STUDIO_COMMAND_BAR_BUILD_MAP.luau — TỰ SINH từ tools/map_data.py (KHÔNG SỬA TAY)\n"
        "-- Dán toàn bộ vào Command Bar của Roblox Studio (chế độ Edit) để dựng lại Workspace.ToyRoomMap.\n"
        "-- Các khối chính: GiantDeskTop, DeskLegFL..BR, BookStep_1..5, GiantKeyboard + Key_1..24, GiantBedPillow,\n"
        "-- EnlargerMachine, PaperclipAnchor_1..12, Part_*, GoldButton_*, Zone_*, CatBoss, VacuumBot, MopBot.\n\n"
        f"{ENTRY_TYPE}\n"
        f"{BUILDER_LUAU}\n"
        "local ENTRIES: { Entry } = {\n"
        f"{body}\n"
        "}\n\n"
        'local old = workspace:FindFirstChild("ToyRoomMap")\n'
        "if old then\n\told:Destroy()\nend\n"
        'local root = Instance.new("Folder")\n'
        'root.Name = "ToyRoomMap"\n'
        "buildEntries(root, ENTRIES)\n"
        "root.Parent = workspace\n"
        'print("[ToyRoom] Đã dựng " .. tostring(#ENTRIES) .. " khối vào Workspace.ToyRoomMap")\n'
    )
    COMMAND_BAR_OUT.write_text(txt, encoding="utf-8", newline="\n")


# ---------------------------------------------------------------------------
# 2) Workspace XML
# ---------------------------------------------------------------------------
def part_xml(ref: RefGen, p: P, indent: str) -> tuple[str, str]:
    r = rot_matrix(p.rot)
    cr, cg, cb = (round(c / 255.0, 6) for c in p.color)
    spawn = '<bool name="Neutral">true</bool><bool name="Enabled">true</bool>' if p.cls == "SpawnLocation" else ""
    can_query = "true" if (p.collide or p.name.startswith("Zone_")) else "false"
    rid = ref.next()
    xml = (
        f'{indent}<Item class="{p.cls}" referent="{rid}"><Properties>'
        f'<string name="Name">{escape(p.name)}</string>'
        f'<bool name="Anchored">true</bool><bool name="CanCollide">{"true" if p.collide else "false"}</bool>'
        f'<bool name="CanTouch">{"true" if p.collide else "false"}</bool><bool name="CanQuery">{can_query}</bool>'
        f'<float name="Transparency">{p.transp:.3f}</float><token name="Material">{MAT.get(p.mat, 272)}</token>'
        f'<token name="shape">{SHAPE[p.shape]}</token>{spawn}'
        f'<token name="TopSurface">0</token><token name="BottomSurface">0</token>'
        f"<Color3 name=\"Color\"><R>{cr}</R><G>{cg}</G><B>{cb}</B></Color3>"
        f'<Vector3 name="size"><X>{num(p.size[0])}</X><Y>{num(p.size[1])}</Y><Z>{num(p.size[2])}</Z></Vector3>'
        f'<CoordinateFrame name="CFrame"><X>{num(p.pos[0])}</X><Y>{num(p.pos[1])}</Y><Z>{num(p.pos[2])}</Z>'
        f"<R00>{num(r[0][0])}</R00><R01>{num(r[0][1])}</R01><R02>{num(r[0][2])}</R02>"
        f"<R10>{num(r[1][0])}</R10><R11>{num(r[1][1])}</R11><R12>{num(r[1][2])}</R12>"
        f"<R20>{num(r[2][0])}</R20><R21>{num(r[2][1])}</R21><R22>{num(r[2][2])}</R22></CoordinateFrame>"
        f"</Properties></Item>\n"
    )
    return xml, rid


def build_map(ref: RefGen, layout: list[P]) -> str:
    # cây nhóm: path -> (children xml list, primary ref)
    tree: dict[str, dict] = {"": {"items": [], "primary": None, "children": {}}}

    def node(path: str) -> dict:
        if path == "":
            return tree[""]
        cur = tree[""]
        acc = ""
        for seg in path.split("/"):
            acc = f"{acc}/{seg}" if acc else seg
            cur = cur["children"].setdefault(seg, {"items": [], "primary": None, "children": {}})
        return cur

    for p in layout:
        n = node(p.group)
        xml, rid = part_xml(ref, p, "")
        n["items"].append(xml)
        if p.primary:
            n["primary"] = rid

    def emit(name: str, n: dict, depth: int) -> str:
        ind = "  " * depth
        is_model = name.startswith("@")
        cls = "Model" if is_model else "Folder"
        clean = name[1:] if is_model else name
        rid = ref.next()
        primary = f'<Ref name="PrimaryPart">{n["primary"]}</Ref>' if (is_model and n["primary"]) else ""
        inner = "".join(ind + "  " + it for it in n["items"])
        inner += "".join(emit(k, v, depth + 1) for k, v in n["children"].items())
        return f'{ind}<Item class="{cls}" referent="{rid}"><Properties><string name="Name">{escape(clean)}</string>{primary}</Properties>\n{inner}{ind}</Item>\n'

    return emit("ToyRoomMap", tree[""], 2)


def script_xml(ref: RefGen, cls: str, name: str, src: str, children: str = "") -> str:
    return f"""    <Item class="{cls}" referent="{ref.next()}"><Properties><string name="Name">{escape(name)}</string><ProtectedString name="Source">{cdata(src)}</ProtectedString></Properties>\n{children}    </Item>\n"""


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
    layout = build_layout()
    write_map_layout(layout)
    write_command_bar(layout)

    r1 = RefGen()
    map_xml = build_map(r1, layout)
    sh1, sv1, cl1 = code_sections(r1)
    RBXLX_OUT.write_text(f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External><External>nil</External>
  <Item class="Workspace" referent="{r1.next()}"><Properties><string name="Name">Workspace</string><float name="Gravity">196.2</float></Properties>
{map_xml}  </Item>
  <Item class="Lighting" referent="{r1.next()}"><Properties><string name="Name">Lighting</string><float name="Brightness">2.6</float><float name="ClockTime">11.5</float><Color3 name="Ambient"><R>0.62</R><G>0.64</G><B>0.7</B></Color3><Color3 name="OutdoorAmbient"><R>0.78</R><G>0.82</G><B>0.88</B></Color3><float name="EnvironmentDiffuseScale">1</float><float name="EnvironmentSpecularScale">1</float></Properties></Item>
  <Item class="ReplicatedStorage" referent="{r1.next()}"><Properties><string name="Name">ReplicatedStorage</string></Properties>
{sh1}  </Item>
  <Item class="ServerScriptService" referent="{r1.next()}"><Properties><string name="Name">ServerScriptService</string></Properties>
{sv1}  </Item>
  <Item class="StarterPlayer" referent="{r1.next()}"><Properties><string name="Name">StarterPlayer</string></Properties><Item class="StarterPlayerScripts" referent="{r1.next()}"><Properties><string name="Name">StarterPlayerScripts</string></Properties>
{cl1}    </Item></Item>
</roblox>
""", encoding="utf-8")

    r2 = RefGen()
    sh2, sv2, cl2 = code_sections(r2)
    RBXMX_OUT.write_text(f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External><External>nil</External>
  <Item class="Folder" referent="{r2.next()}"><Properties><string name="Name">{PROJECT_NAME}_Package</string></Properties>
{sh2}{sv2}{cl2}  </Item>
</roblox>
""", encoding="utf-8")

    SOURCEMAP_OUT.write_text(json.dumps({
        "name": PROJECT_NAME,
        "className": "DataModel",
        "children": [
            {"name": "ReplicatedStorage", "className": "ReplicatedStorage", "children": [{"name": "Shared", "className": "Folder", "filePaths": ["src/shared"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/shared/{p.name}"]} for p in sorted((SRC_DIR / "shared").glob("*.luau"))]}]},
            {"name": "ServerScriptService", "className": "ServerScriptService", "children": [{"name": "Server", "className": "Script", "filePaths": ["src/server", "src/server/init.server.luau"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/server/{p.name}"]} for p in sorted((SRC_DIR / "server").glob("*.luau")) if p.name != "init.server.luau"]}]},
            {"name": "StarterPlayer", "className": "StarterPlayer", "children": [{"name": "StarterPlayerScripts", "className": "StarterPlayerScripts", "children": [{"name": "Client", "className": "LocalScript", "filePaths": ["src/client", "src/client/init.client.luau"], "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/client/{p.name}"]} for p in sorted((SRC_DIR / "client").glob("*.luau")) if p.name != "init.client.luau"]}]}]},
        ],
    }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[OK] Built {RBXLX_OUT.name} ({RBXLX_OUT.stat().st_size / 1024:.1f} KB) · {len(layout)} khối map")


if __name__ == "__main__":
    main()
