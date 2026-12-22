--!strict
-- STUDIO_COMMAND_BAR_BUILD_MAP.luau
-- Dán vào Command Bar trong Roblox Studio để dựng lại Phòng Ngủ Khổng Lồ Micro-World: Toy Room

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local old = Workspace:FindFirstChild("ToyRoomMap")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "ToyRoomMap"
folder.Parent = Workspace

local function mk(name: string, size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material, collide: boolean?, transp: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Color = col
	p.Material = mat
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.Transparency = transp or 0
	p.Parent = folder
	return p
end

mk("BedroomRug", Vector3.new(120, 1, 120), Vector3.new(0, -0.5, 0), Color3.fromRGB(254, 243, 199), Enum.Material.Fabric)
mk("WallNorth", Vector3.new(120, 62, 2), Vector3.new(0, 31, -60), Color3.fromRGB(186, 230, 253), Enum.Material.SmoothPlastic)
mk("WallSouth", Vector3.new(120, 62, 2), Vector3.new(0, 31, 60), Color3.fromRGB(254, 226, 226), Enum.Material.SmoothPlastic)
mk("WallWest", Vector3.new(2, 62, 120), Vector3.new(-60, 31, 0), Color3.fromRGB(254, 249, 195), Enum.Material.SmoothPlastic)
mk("WallEast", Vector3.new(2, 62, 120), Vector3.new(60, 31, 0), Color3.fromRGB(220, 252, 231), Enum.Material.SmoothPlastic)
mk("GiantDeskTop", Vector3.new(88, 3, 44), Vector3.new(0, 24.5, -24), Color3.fromRGB(180, 118, 66), Enum.Material.WoodPlanks)
mk("DeskLegFL", Vector3.new(5, 24, 5), Vector3.new(-38, 12, -8), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
mk("DeskLegFR", Vector3.new(5, 24, 5), Vector3.new(38, 12, -8), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
mk("DeskLegBL", Vector3.new(5, 24, 5), Vector3.new(-38, 12, -40), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
mk("DeskLegBR", Vector3.new(5, 24, 5), Vector3.new(38, 12, -40), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
mk("GiantKeyboard", Vector3.new(28, 2.2, 10), Vector3.new(-10, 27.1, -18), Color3.fromRGB(30, 41, 59), Enum.Material.Plastic)
mk("GiantCoffeeMug", Vector3.new(10, 11, 10), Vector3.new(28, 31.5, -16), Color3.fromRGB(248, 250, 252), Enum.Material.SmoothPlastic)
mk("BookStep_1", Vector3.new(16, 4, 12), Vector3.new(-18, 2, 14), Color3.fromRGB(239, 68, 68), Enum.Material.SmoothPlastic)
mk("BookStep_2", Vector3.new(15, 4, 12), Vector3.new(-18, 6, 8), Color3.fromRGB(59, 130, 246), Enum.Material.SmoothPlastic)
mk("BookStep_3", Vector3.new(14, 4, 12), Vector3.new(-18, 10, 2), Color3.fromRGB(34, 197, 94), Enum.Material.SmoothPlastic)
mk("BookStep_4", Vector3.new(14, 4, 12), Vector3.new(-18, 14, -4), Color3.fromRGB(245, 158, 11), Enum.Material.SmoothPlastic)
mk("BookStep_5", Vector3.new(14, 6, 12), Vector3.new(-18, 19, -8), Color3.fromRGB(168, 85, 247), Enum.Material.SmoothPlastic)
mk("GiantBedPillow", Vector3.new(26, 10, 24), Vector3.new(36, 5, 16), Color3.fromRGB(147, 197, 253), Enum.Material.Fabric)
mk("WindowSill", Vector3.new(44, 3, 14), Vector3.new(0, 40.5, -52), Color3.fromRGB(226, 232, 240), Enum.Material.Marble)
mk("EnlargerMachine", Vector3.new(10, 6, 8), Vector3.new(0, 43.5, -52), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false, 0.2)
mk("CatBossBody", Vector3.new(12, 10, 18), Vector3.new(22, 5, 42), Color3.fromRGB(249, 115, 22), Enum.Material.Fabric, false)
mk("CatBossHead", Vector3.new(9, 8, 8), Vector3.new(22, 9, 32), Color3.fromRGB(251, 146, 60), Enum.Material.Fabric, false)
mk("VacuumBot", Vector3.new(11, 4, 11), Vector3.new(-28, 2, 34), Color3.fromRGB(71, 85, 105), Enum.Material.Metal, false)
mk("VacuumWarningRing", Vector3.new(18, 0.4, 18), Vector3.new(-28, 0.25, 34), Color3.fromRGB(239, 68, 68), Enum.Material.Neon, false, 0.6)

local anchors = {
	Vector3.new(-22, 29, 4),
	Vector3.new(22, 29, 4),
	Vector3.new(-24, 30, -24),
	Vector3.new(24, 30, -24),
	Vector3.new(0, 38, -36),
	Vector3.new(0, 46, -50),
}
for aIdx, aPos in ipairs(anchors) do
	local anchor = mk("PaperclipAnchor_" .. tostring(aIdx), Vector3.new(2.8, 2.8, 2.8), aPos, Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)
	anchor.Shape = Enum.PartType.Ball
end
local partsList = {
	{ id = "battery", pos = Vector3.new(-32, 3.5, 22), col = Color3.fromRGB(250, 204, 21) },
	{ id = "button", pos = Vector3.new(36, 12.5, 16), col = Color3.fromRGB(249, 115, 22) },
	{ id = "copper_coil", pos = Vector3.new(-28, 28.5, -20), col = Color3.fromRGB(56, 189, 248) },
	{ id = "prism", pos = Vector3.new(26, 28.5, -22), col = Color3.fromRGB(168, 85, 247) },
}
for _, pSpec in ipairs(partsList) do
	local partOrb = mk("Part_" .. pSpec.id, Vector3.new(3.5, 3.5, 3.5), pSpec.pos, pSpec.col, Enum.Material.Neon, false)
	partOrb.Shape = Enum.PartType.Ball
end

local spawn = Instance.new("SpawnLocation")
spawn.Name = "ToyRoomSpawn"
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 0.5, 32)
spawn.Anchored = true
spawn.Neutral = true
spawn.Color = Color3.fromRGB(34, 197, 94)
spawn.Parent = folder

Lighting.ClockTime = 11.5
Lighting.Brightness = 2.8
print("[OK] Built ToyRoomMap!")
