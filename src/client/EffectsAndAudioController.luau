--!strict
-- src/client/EffectsAndAudioController.luau
-- SFX + hiệu ứng màn hình (rung camera, nháy sáng) cho Game 13: Micro-World: Toy Room

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local EffectsAndAudioController = {}

local sfxEnabled = true
local flashFrame: Frame? = nil
local shakeLeft = 0
local shakeTotal = 0
local shakeStrength = 0
local shakeConn: RBXScriptConnection? = nil

local SOUNDS = {
	ping = "rbxasset://sounds/electronicpingshort.wav",
	swoosh = "rbxasset://sounds/swoosh.wav",
	click = "rbxasset://sounds/button.wav",
}

function EffectsAndAudioController.setSfxEnabled(enabled: boolean)
	sfxEnabled = enabled
end

function EffectsAndAudioController.isSfxEnabled(): boolean
	return sfxEnabled
end

local function play(id: string, pitch: number, volume: number)
	if not sfxEnabled then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = math.clamp(pitch, 0.5, 2.0)
	s.Volume = math.clamp(volume, 0.05, 0.6)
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
	f.BackgroundTransparency = 1 - math.clamp(strength, 0.05, 0.7)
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
