--!strict
-- src/client/EffectsAndAudioController.luau
-- SFX vui tươi cho Game 13: Micro-World: Toy Room

local SoundService = game:GetService("SoundService")

local EffectsAndAudioController = {}
local sfxEnabled = true

function EffectsAndAudioController.setSfxEnabled(enabled: boolean)
	sfxEnabled = enabled
end

function EffectsAndAudioController.isSfxEnabled(): boolean
	return sfxEnabled
end

function EffectsAndAudioController.playTone(pitch: number, volume: number)
	if not sfxEnabled then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.PlaybackSpeed = math.clamp(pitch, 0.5, 2.0)
	s.Volume = math.clamp(volume, 0.05, 0.6)
	s.Parent = SoundService
	s:Play()
	task.delay(0.8, function()
		s:Destroy()
	end)
end

return EffectsAndAudioController
