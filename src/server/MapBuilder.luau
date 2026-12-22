--!strict
-- src/server/MapBuilder.luau
-- Dựng Phòng Ngủ Khổng Lồ tươi sáng: Thảm, Bàn học gỗ, Chồng Sách, Bàn Phím, Đảo Giường Gối, Mèo Boss, Máy Hút Bụi, Máy Phóng To

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local MapBuilder = {}

local function mk(parent: Instance, name: string, size: Vector3, pos: Vector3, col: Color3, mat: Enum.Material, collide: boolean?, transp: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Color = col
	p.Material = mat
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.Transparency = transp or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function MapBuilder.ensureMapBuilt(): Folder
	local existing = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = GameConfig.MAP_FOLDER_NAME
	folder.Parent = Workspace

	-- Thảm phòng ngủ sáng ấm áp
	mk(folder, "BedroomRug", Vector3.new(120, 1, 120), Vector3.new(0, -0.5, 0), Color3.fromRGB(254, 243, 199), Enum.Material.Fabric)
	mk(folder, "WallNorth", Vector3.new(120, 62, 2), Vector3.new(0, 31, -60), Color3.fromRGB(186, 230, 253), Enum.Material.SmoothPlastic)
	mk(folder, "WallSouth", Vector3.new(120, 62, 2), Vector3.new(0, 31, 60), Color3.fromRGB(254, 226, 226), Enum.Material.SmoothPlastic)
	mk(folder, "WallWest", Vector3.new(2, 62, 120), Vector3.new(-60, 31, 0), Color3.fromRGB(254, 249, 195), Enum.Material.SmoothPlastic)
	mk(folder, "WallEast", Vector3.new(2, 62, 120), Vector3.new(60, 31, 0), Color3.fromRGB(220, 252, 231), Enum.Material.SmoothPlastic)

	-- Bàn học gỗ khổng lồ (mặt bàn tại Y=26) + 4 chân bàn
	mk(folder, "GiantDeskTop", Vector3.new(88, 3, 44), Vector3.new(0, 24.5, -24), Color3.fromRGB(180, 118, 66), Enum.Material.WoodPlanks)
	mk(folder, "DeskLegFL", Vector3.new(5, 24, 5), Vector3.new(-38, 12, -8), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
	mk(folder, "DeskLegFR", Vector3.new(5, 24, 5), Vector3.new(38, 12, -8), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
	mk(folder, "DeskLegBL", Vector3.new(5, 24, 5), Vector3.new(-38, 12, -40), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)
	mk(folder, "DeskLegBR", Vector3.new(5, 24, 5), Vector3.new(38, 12, -40), Color3.fromRGB(140, 88, 46), Enum.Material.Wood)

	-- Bàn phím cơ khổng lồ & Cốc cà phê trên mặt bàn
	mk(folder, "GiantKeyboard", Vector3.new(28, 2.2, 10), Vector3.new(-10, 27.1, -18), Color3.fromRGB(30, 41, 59), Enum.Material.Plastic)
	mk(folder, "GiantCoffeeMug", Vector3.new(10, 11, 10), Vector3.new(28, 31.5, -16), Color3.fromRGB(248, 250, 252), Enum.Material.SmoothPlastic)

	-- Cầu thang Chồng Sách dẫn lên bàn
	mk(folder, "BookStep_1", Vector3.new(16, 4, 12), Vector3.new(-18, 2, 14), Color3.fromRGB(239, 68, 68), Enum.Material.SmoothPlastic)
	mk(folder, "BookStep_2", Vector3.new(15, 4, 12), Vector3.new(-18, 6, 8), Color3.fromRGB(59, 130, 246), Enum.Material.SmoothPlastic)
	mk(folder, "BookStep_3", Vector3.new(14, 4, 12), Vector3.new(-18, 10, 2), Color3.fromRGB(34, 197, 94), Enum.Material.SmoothPlastic)
	mk(folder, "BookStep_4", Vector3.new(14, 4, 12), Vector3.new(-18, 14, -4), Color3.fromRGB(245, 158, 11), Enum.Material.SmoothPlastic)
	mk(folder, "BookStep_5", Vector3.new(14, 6, 12), Vector3.new(-18, 19, -8), Color3.fromRGB(168, 85, 247), Enum.Material.SmoothPlastic)

	-- Đảo Giường Gối bên phải
	mk(folder, "GiantBedPillow", Vector3.new(26, 10, 24), Vector3.new(36, 5, 16), Color3.fromRGB(147, 197, 253), Enum.Material.Fabric)

	-- Bậu Cửa Sổ & Bệ Máy Phóng To thoát hiểm (Y=42)
	mk(folder, "WindowSill", Vector3.new(44, 3, 14), Vector3.new(0, 40.5, -52), Color3.fromRGB(226, 232, 240), Enum.Material.Marble)
	mk(folder, "EnlargerMachine", Vector3.new(10, 6, 8), GameConfig.ENLARGER_POS, Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false, 0.2)

	-- 6 Móc Neo Kẹp Giấy phát sáng vàng
	for aIdx, aPos in ipairs(GameConfig.HOOK_ANCHORS) do
		local anchor = mk(folder, "PaperclipAnchor_" .. tostring(aIdx), Vector3.new(2.8, 2.8, 2.8), aPos, Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)
		anchor.Shape = Enum.PartType.Ball
	end

	-- 4 Linh kiện cần gom
	for _, spec in ipairs(GameConfig.PARTS) do
		local pPart = mk(folder, "Part_" .. spec.id, Vector3.new(3.5, 3.5, 3.5), spec.pos, Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3]), Enum.Material.Neon, false)
		pPart.Shape = Enum.PartType.Ball
	end

	-- Boss Mèo Khổng Lồ AI & Máy Hút Bụi lốc xoáy
	mk(folder, "CatBossBody", Vector3.new(12, 10, 18), Vector3.new(22, 5, 42), Color3.fromRGB(249, 115, 22), Enum.Material.Fabric, false)
	mk(folder, "CatBossHead", Vector3.new(9, 8, 8), Vector3.new(22, 9, 32), Color3.fromRGB(251, 146, 60), Enum.Material.Fabric, false)
	mk(folder, "VacuumBot", Vector3.new(11, 4, 11), Vector3.new(-28, 2, 34), Color3.fromRGB(71, 85, 105), Enum.Material.Metal, false)
	mk(folder, "VacuumWarningRing", Vector3.new(18, 0.4, 18), Vector3.new(-28, 0.25, 34), Color3.fromRGB(239, 68, 68), Enum.Material.Neon, false, 0.6)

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
	Lighting.Ambient = Color3.fromRGB(175, 180, 195)
	Lighting.OutdoorAmbient = Color3.fromRGB(210, 220, 235)
	return folder
end

return MapBuilder
