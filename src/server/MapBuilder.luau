--!strict
-- src/server/MapBuilder.luau
-- Dựng Phòng Ngủ + Nhà Bếp Khổng Lồ từ MapLayout (tự sinh từ tools/map_data.py) rồi gắn hiệu ứng:
-- móc kẹp có Attachment cho dây Beam, lốc bụi hút vào trong quanh robot (Pha 2.2), đèn linh kiện, âm thanh phím đàn,
-- ánh sáng điện ảnh (Atmosphere/Bloom/SunRays). Mở .rbxlx thì map đã có sẵn → chỉ gắn hiệu ứng.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))

type Entry = MapLayout.Entry

local MapBuilder = {}

local MATERIALS: { [string]: Enum.Material } = {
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

local function addLight(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local existing = part:FindFirstChildOfClass("PointLight")
	if existing then
		return existing
	end
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end

local function addDustVortex(bot: BasePart)
	if bot:FindFirstChild("DustVortex") then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "VortexAttachment"
	att.Parent = bot
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "DustVortex"
	pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pe.Shape = Enum.ParticleEmitterShape.Cylinder
	pe.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.Color = ColorSequence.new(Color3.fromRGB(214, 211, 209), Color3.fromRGB(148, 163, 184))
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 1) })
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.4) })
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(10, 18)
	pe.RotSpeed = NumberRange.new(-240, 240)
	pe.Rotation = NumberRange.new(0, 360)
	pe.Rate = 3
	pe.LightEmission = 0.1
	pe.Parent = att
	-- khối "lõi lốc" vô hình được xoay dần ở server khi máy bật
	local core = Instance.new("ParticleEmitter")
	core.Name = "DustSparks"
	core.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	core.Shape = Enum.ParticleEmitterShape.Disc
	core.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	core.Color = ColorSequence.new(Color3.fromRGB(250, 250, 249))
	core.Size = NumberSequence.new(0.35)
	core.Lifetime = NumberRange.new(0.5, 0.8)
	core.Speed = NumberRange.new(14, 22)
	core.Rate = 0
	core.Parent = att
end

local function setupLighting()
	Lighting.ClockTime = 11.5
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(158, 163, 178)
	Lighting.OutdoorAmbient = Color3.fromRGB(200, 210, 225)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.22
		a.Haze = 0.6
		a.Color = Color3.fromRGB(254, 243, 199)
		a.Decay = Color3.fromRGB(253, 230, 138)
		a.Glare = 0.15
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local b = Instance.new("BloomEffect")
		b.Intensity = 0.55
		b.Size = 28
		b.Threshold = 1.6
		b.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local c = Instance.new("ColorCorrectionEffect")
		c.Saturation = 0.12
		c.Contrast = 0.06
		c.TintColor = Color3.fromRGB(255, 250, 240)
		c.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local s = Instance.new("SunRaysEffect")
		s.Intensity = 0.06
		s.Spread = 0.6
		s.Parent = Lighting
	end
end

-- Gắn hiệu ứng (gọi được nhiều lần, không nhân đôi)
function MapBuilder.decorate(folder: Folder)
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			local n = d.Name
			if string.sub(n, 1, 16) == "PaperclipAnchor_" then
				if not d:FindFirstChild("HookAttachment") then
					local att = Instance.new("Attachment")
					att.Name = "HookAttachment"
					att.Parent = d
				end
				addLight(d, Color3.fromRGB(253, 224, 71), 10, 1.2)
			elseif string.sub(n, 1, 5) == "Part_" then
				addLight(d, d.Color, 14, 2.2)
				if not d:FindFirstChild("Sparkle") then
					local pe = Instance.new("ParticleEmitter")
					pe.Name = "Sparkle"
					pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					pe.Color = ColorSequence.new(d.Color)
					pe.Size = NumberSequence.new(0.5)
					pe.Lifetime = NumberRange.new(0.6, 1.1)
					pe.Speed = NumberRange.new(1, 3)
					pe.Rate = 6
					pe.LightEmission = 0.8
					pe.Parent = d
				end
			elseif string.sub(n, 1, 4) == "Key_" then
				if not d:FindFirstChild("KeyClick") then
					local s = Instance.new("Sound")
					s.Name = "KeyClick"
					s.SoundId = "rbxasset://sounds/clickfast.wav"
					s.Volume = 0.7
					s.RollOffMaxDistance = 140
					s.Parent = d
				end
			elseif string.sub(n, 1, 12) == "StoveBurner_" then
				local l = addLight(d, Color3.fromRGB(248, 113, 113), 12, 3)
				l.Enabled = false
			elseif n == "EnlargerMachine" or n == "EnlargerMachine_K" then
				addLight(d, d.Color, 18, 2.5)
				if not d:FindFirstChild("EnlargeBurst") then
					local pe = Instance.new("ParticleEmitter")
					pe.Name = "EnlargeBurst"
					pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
					pe.Color = ColorSequence.new(Color3.fromRGB(224, 242, 254), d.Color)
					pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
					pe.Lifetime = NumberRange.new(0.8, 1.6)
					pe.Speed = NumberRange.new(10, 26)
					pe.SpreadAngle = Vector2.new(180, 180)
					pe.Rate = 0
					pe.LightEmission = 1
					pe.Parent = d
				end
			elseif n == "MonitorGlow" then
				if not d:FindFirstChildOfClass("SurfaceLight") then
					local sl = Instance.new("SurfaceLight")
					sl.Face = Enum.NormalId.Back
					sl.Color = Color3.fromRGB(125, 211, 252)
					sl.Range = 18
					sl.Brightness = 1.2
					sl.Parent = d
				end
			elseif n == "DeskLampHead" then
				if not d:FindFirstChildOfClass("SpotLight") then
					local sp = Instance.new("SpotLight")
					sp.Face = Enum.NormalId.Bottom
					sp.Color = Color3.fromRGB(254, 243, 199)
					sp.Range = 30
					sp.Angle = 70
					sp.Brightness = 2
					sp.Parent = d
				end
			elseif n == "SkySun" then
				addLight(d, Color3.fromRGB(254, 240, 138), 40, 1.5)
			end
		end
	end
	for _, botName in ipairs({ "VacuumBot", "MopBot" }) do
		local m = folder:FindFirstChild(botName, true)
		local bot = if m then m:FindFirstChild(botName) else nil
		if bot and bot:IsA("BasePart") then
			addDustVortex(bot)
		end
	end
	local cat = folder:FindFirstChild("CatBoss")
	if cat and cat:IsA("Model") then
		for _, eye in ipairs({ "CatBossEyeL", "CatBossEyeR" }) do
			local e = cat:FindFirstChild(eye)
			if e and e:IsA("BasePart") then
				addLight(e, e.Color, 8, 1)
			end
		end
		local body = cat:FindFirstChild("CatBossBody")
		if body and not body:FindFirstChild("Meow") then
			local s = Instance.new("Sound")
			s.Name = "Meow"
			s.SoundId = "rbxasset://sounds/swoosh.wav"
			s.PlaybackSpeed = 1.65
			s.Volume = 0.55
			s.RollOffMaxDistance = 200
			s.Parent = body
		end
	end
	setupLighting()
end

function MapBuilder.ensureMapBuilt(): Folder
	local existing = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		MapBuilder.decorate(existing)
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = GameConfig.MAP_FOLDER_NAME
	buildEntries(folder, MapLayout)
	folder.Parent = Workspace
	MapBuilder.decorate(folder)
	return folder
end

return MapBuilder
