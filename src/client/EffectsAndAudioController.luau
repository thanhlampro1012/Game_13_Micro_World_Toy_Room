--!strict
-- src/client/EffectsAndAudioController.luau
-- SFX + hiệu ứng màn hình (rung camera, nháy sáng) cho Game 13: Micro-World: Toy Room

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Progression = require(Shared:WaitForChild("Progression"))

local EffectsAndAudioController = {}

local sfxEnabled = true
local sfxVolume = 0.45
local bgmVolume = 0.22
local reduceMotion = false
local graphicsQuality = 3
local bgmSound: Sound? = nil
local flashFrame: Frame? = nil
local shakeLeft = 0
local shakeTotal = 0
local shakeStrength = 0
local shakeConn: RBXScriptConnection? = nil

local BGM_ASSET_ID = 0 -- Điền Audio Asset ID khi upload nhạc nền Toy Room (không lặp âm uuhhh.mp3)

local SOUNDS = {
	ping = "rbxasset://sounds/electronicpingshort.wav",
	swoosh = "rbxasset://sounds/swoosh.wav",
	click = "rbxasset://sounds/button.wav",
	bgm = if BGM_ASSET_ID > 0 then ("rbxassetid://" .. tostring(BGM_ASSET_ID)) else "",
}

local function syncBgm()
	local snd = bgmSound
	if SOUNDS.bgm == "" or bgmVolume <= 0.01 then
		if snd then
			snd.Volume = 0
			if snd.IsPlaying then
				snd:Stop()
			end
		end
		return
	end
	if not snd or snd.Parent == nil then
		local ok, created = pcall(function(): Sound
			local s = Instance.new("Sound")
			s.Name = "ToyRoomAmbientBGM"
			s.SoundId = SOUNDS.bgm
			s.Looped = true
			s.PlaybackSpeed = 1.0
			s.Volume = bgmVolume * 0.25
			s.Parent = SoundService
			return s
		end)
		if ok then
			local createdSnd = created :: Sound
			bgmSound = createdSnd
			snd = createdSnd
		end
	end
	if snd then
		local active = snd :: Sound
		active.Volume = bgmVolume * 0.25
		if not active.IsPlaying then
			pcall(function()
				active:Play()
			end)
		end
	end
end

function EffectsAndAudioController.setSfxEnabled(enabled: boolean)
	sfxEnabled = enabled
end

function EffectsAndAudioController.isSfxEnabled(): boolean
	return sfxEnabled
end

function EffectsAndAudioController.setSfxVolume(v: number)
	sfxVolume = math.clamp(v, 0, 1)
end

function EffectsAndAudioController.getSfxVolume(): number
	return sfxVolume
end

function EffectsAndAudioController.setBgmVolume(v: number)
	bgmVolume = math.clamp(v, 0, 0.75)
	syncBgm()
end

function EffectsAndAudioController.getBgmVolume(): number
	return bgmVolume
end

function EffectsAndAudioController.setReduceMotion(on: boolean)
	reduceMotion = on
	if on then
		shakeLeft = 0
		shakeStrength = 0
	end
end

function EffectsAndAudioController.isReduceMotion(): boolean
	return reduceMotion
end

local function applyGraphicsQuality(level: number)
	pcall(function()
		Lighting.GlobalShadows = level >= 3
	end)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Density = if level == 1 then 0.08 elseif level == 2 then 0.16 else 0.22
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = level >= 2
		bloom.Intensity = if level == 2 then 0.35 else 0.55
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = level >= 3
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		cc.Enabled = level >= 2
	end
	local mapFolder = Workspace:FindFirstChild(GameConfig.MAP_FOLDER_NAME)
	if mapFolder then
		local allowDecor = level >= 2
		for _, inst in ipairs(mapFolder:GetDescendants()) do
			if inst:IsA("ParticleEmitter") then
				if inst.Name == "Sparkle" or inst.Name == "DustSparks" then
					inst.Enabled = allowDecor
				end
			elseif inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
				inst.Enabled = allowDecor
			end
		end
	end
end

function EffectsAndAudioController.setGraphicsQuality(level: number): number
	local clamped = Progression.clampGraphicsQuality(level)
	graphicsQuality = clamped
	applyGraphicsQuality(clamped)
	return clamped
end

function EffectsAndAudioController.getGraphicsQuality(): number
	return graphicsQuality
end

local function play(id: string, pitch: number, volume: number)
	if not sfxEnabled or sfxVolume <= 0.01 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = math.clamp(pitch, 0.5, 2.0)
	s.Volume = math.clamp(volume * (sfxVolume / 0.45), 0.03, 0.85)
	s.Parent = SoundService
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(3, function()
		if s.Parent ~= nil then
			s:Destroy()
		end
	end)
end

function EffectsAndAudioController.playTone(pitch: number, volume: number)
	play(SOUNDS.ping, pitch, volume)
end

function EffectsAndAudioController.playSwoosh(pitch: number)
	play(SOUNDS.swoosh, pitch, 0.35)
end

function EffectsAndAudioController.playClick()
	play(SOUNDS.click, 1.1, 0.25)
end

-- Chuỗi nốt ngắn (giai điệu thành tựu / qua phòng)
function EffectsAndAudioController.playJingle(pitches: { number })
	for i, p in ipairs(pitches) do
		task.delay((i - 1) * 0.12, function()
			play(SOUNDS.ping, p, 0.3)
		end)
	end
end

function EffectsAndAudioController.init(gui: ScreenGui)
	local f = Instance.new("Frame")
	f.Name = "ScreenFlash"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Active = false
	f.ZIndex = 50
	f.Parent = gui
	flashFrame = f
end

function EffectsAndAudioController.flash(color: Color3, strength: number)
	local f = flashFrame
	if not f then
		return
	end
	f.BackgroundColor3 = color
	local eff = if reduceMotion then strength * 0.25 else strength
	f.BackgroundTransparency = 1 - math.clamp(eff, 0.05, 0.7)
	TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
end

local function humanoid(): Humanoid?
	local ch = Players.LocalPlayer.Character
	if not ch then
		return nil
	end
	return ch:FindFirstChildOfClass("Humanoid")
end

-- Rung camera bằng Humanoid.CameraOffset, tắt dần trong `seconds`
function EffectsAndAudioController.shake(strength: number, seconds: number)
	if reduceMotion then
		return
	end
	shakeStrength = math.max(shakeStrength * (shakeLeft / math.max(shakeTotal, 0.01)), math.clamp(strength, 0, 1.5))
	shakeLeft = math.max(shakeLeft, seconds)
	shakeTotal = shakeLeft
	if shakeConn then
		return
	end
	shakeConn = RunService.RenderStepped:Connect(function(dt: number)
		shakeLeft -= dt
		local hum = humanoid()
		if shakeLeft <= 0 then
			if hum then
				hum.CameraOffset = Vector3.zero
			end
			local c = shakeConn
			if c then
				c:Disconnect()
			end
			shakeConn = nil
			shakeLeft = 0
			shakeStrength = 0
			return
		end
		if hum then
			local k = shakeStrength * (shakeLeft / shakeTotal)
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, (math.random() - 0.5) * k * 0.5)
		end
	end)
end

return EffectsAndAudioController
