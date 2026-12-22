--!strict
-- Camera path, shake, lens, flash, bloom and the darkened world.
-- Whatever it changes, Release puts back.

local Lighting = game:GetService("Lighting")

local EasingUtil = require(script.Parent.EasingUtil)
local Config = require(script.Parent.TimelineConfig)

local ramp, smooth, window, lerp = EasingUtil.Ramp, EasingUtil.Smooth, EasingUtil.Window, EasingUtil.Lerp

local NIGHT = {
	ClockTime = 0,
	Brightness = 0,
	Ambient = Color3.fromRGB(10, 8, 20),
	OutdoorAmbient = Color3.fromRGB(8, 7, 18),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0.2,
	ExposureCompensation = 0,
	GlobalShadows = false,
}

local FLASH_TINT = Color3.fromRGB(214, 176, 255)

local ScreenPresenter = {}
ScreenPresenter.__index = ScreenPresenter

function ScreenPresenter.new(options)
	return setmetatable({ Options = options, Saved = nil :: any }, ScreenPresenter)
end

function ScreenPresenter:Take()
	if self.Saved then
		return
	end
	local camera = workspace.CurrentCamera
	local saved = { Camera = camera, Lighting = {}, Effects = {} }
	self.Saved = saved
	if self.Options.CinematicCamera then
		saved.CameraType = camera.CameraType
		saved.CFrame = camera.CFrame
		saved.FieldOfView = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if self.Options.DimWorld then
		for key, value in NIGHT do
			saved.Lighting[key] = (Lighting :: any)[key];
			(Lighting :: any)[key] = value
		end
		-- The place's own haze and post effects would grey out the black.
		for _, child in Lighting:GetChildren() do
			if child:IsA("PostEffect") and child.Enabled then
				saved.Effects[child] = true
				child.Enabled = false
			elseif child:IsA("Atmosphere") then
				saved.Atmosphere = child
				saved.Density = child.Density
				child.Density = 0
			elseif child:IsA("Sky") then
				saved.Sky = child
				child.Parent = nil
			end
		end
		local sky = Instance.new("Sky") -- An empty skybox: black space, no stars or sun.
		sky.Name = "EnergyCollisionSky"
		for _, face in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
			(sky :: any)["Skybox" .. face] = ""
		end
		sky.CelestialBodiesShown = false
		sky.StarCount = 0
		sky.Parent = Lighting
		self.Sky = sky
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "EnergyCollisionBloom"
	bloom.Threshold = 1.5
	bloom.Size = 26
	bloom.Parent = camera
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "EnergyCollisionGrade"
	grade.Parent = camera
	self.Bloom, self.Grade = bloom, grade
end

function ScreenPresenter:Release()
	local saved = self.Saved
	if not saved then
		return
	end
	self.Saved = nil
	self.Bloom:Destroy()
	self.Grade:Destroy()
	if self.Sky then
		self.Sky:Destroy()
		self.Sky = nil
	end
	for key, value in saved.Lighting do
		(Lighting :: any)[key] = value
	end
	for effect in saved.Effects do
		effect.Enabled = true
	end
	if saved.Atmosphere then
		saved.Atmosphere.Density = saved.Density
	end
	if saved.Sky then
		saved.Sky.Parent = Lighting
	end
	if saved.CameraType then
		saved.Camera.CameraType = saved.CameraType
		saved.Camera.CFrame = saved.CFrame
		saved.Camera.FieldOfView = saved.FieldOfView
	end
end

-- Fits both orbs into the frame, then reports how far its corners reach.
function ScreenPresenter:Measure(view)
	local size = workspace.CurrentCamera.ViewportSize
	local aspect = math.max(size.X, 1) / math.max(size.Y, 1)
	local halfHeight = math.max(Config.HalfHeight, Config.MinHalfWidth / aspect)
	view.HalfHeight = halfHeight
	view.HalfWidth = halfHeight * aspect
	view.Radius = math.sqrt(view.HalfWidth ^ 2 + halfHeight ^ 2)
	view.Distance = halfHeight / math.tan(math.rad(Config.FieldOfView) / 2)

	-- Where the lowest view ray meets the ground, with room for the lens punch.
	local pitch = math.rad(Config.CameraPitch)
	local eyeHeight = view.Height + view.Distance * math.sin(pitch)
	local ground = eyeHeight / math.sin(pitch + math.rad(Config.FieldOfView / 2 + 8))
	view.Lift = math.floor(math.clamp(view.Distance - ground, 0, view.Distance * 0.6))
end

function ScreenPresenter:Update(t: number, view)
	local since = t - Config.Burst
	local afterHit = t - Config.Impact

	if self.Options.CinematicCamera then
		local camera = self.Saved.Camera
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable -- A respawn hands it back to the player.
		end
		-- Lean in while charging, squeeze on the held breath, then blow open.
		local charge = smooth(ramp(t, 0.3, Config.Impact)) * (1 - smooth(ramp(t, 5.2, Config.Clear)))
		local squeeze = smooth(ramp(t, Config.Compress, Config.Burst - 0.03))
		local fov = Config.FieldOfView - 3 * charge
		if since < 0 then
			fov -= 9 * squeeze
		else
			fov += 17 * smooth(ramp(since, 0, 0.09)) * (1 - smooth(ramp(since, 0.12, 2.6)))
		end
		camera.FieldOfView = fov

		local shake = 0.05 * ramp(t, Config.Accelerate, Config.Impact) ^ 3
		if t >= Config.Impact and t < Config.Core then
			shake = 0.35 + 0.7 * math.exp(-9 * afterHit)
		elseif since >= 0 then
			shake = 3.4 * math.exp(-2.6 * since) * (1 - ramp(since, 1.6, 2.4))
		elseif t >= Config.Core then
			shake = 0.08
		end
		local n = t * 13
		local roll = CFrame.Angles(
			math.rad(shake * 1.6 * math.noise(n, 0.5)),
			math.rad(shake * 1.6 * math.noise(n, 7.5)),
			math.rad(shake * 2.2 * math.noise(n, 13.5))
		)
		-- One full sway per loop, so the camera meets itself at the seam.
		local yaw = math.rad(Config.CameraSway) * math.sin(t / Config.Duration * math.pi * 2)
		local orbit = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-Config.CameraPitch), 0, 0)
		camera.CFrame = view.Origin * orbit * CFrame.new(0, 0, view.Distance) * roll
	end

	local flash = if since >= 0 then (1 - ramp(since, 0.03, 0.13)) ^ 2 else 0
	local hitFlash = window(t, Config.Impact - 0.02, Config.Impact, Config.Impact + 0.03, Config.Impact + 0.2)
	local breath = window(t, Config.Compress + 0.1, Config.Core, Config.Burst - 0.01, Config.Burst)
	local grade = self.Grade
	-- Two frames of hard black and white sell the hit, then the white takes over.
	local stark = window(t, Config.Burst - 0.05, Config.Burst - 0.02, Config.Burst + 0.03, Config.Burst + 0.07)
	grade.Brightness = flash * 0.95 + hitFlash * 0.03 - breath * 0.06
	grade.Contrast = 0.08 + stark * 0.8 + breath * 0.15
	-- Below -1 the engine inverts hues: violet turns green.
	grade.Saturation = math.max(0.12 - stark * 1.1, -0.9)
	grade.TintColor = Color3.new(1, 1, 1):Lerp(FLASH_TINT, flash)
	self.Bloom.Intensity = lerp(0.25, 0.5, math.max(flash, window(t, 2.6, 2.9, 4.6, 6)))
end

return ScreenPresenter
