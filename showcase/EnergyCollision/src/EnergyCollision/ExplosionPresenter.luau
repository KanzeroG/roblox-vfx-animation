--!strict
-- The burst: hot core, spikes in two scales, 3D shockwaves, lightning to the
-- edge of the frame, and a violet wash behind all of it.

local EasingUtil = require(script.Parent.EasingUtil)
local SpriteFactory = require(script.Parent.SpriteFactory)
local TextureConfig = require(script.Parent.TextureConfig)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors
local ramp, hash, window, outExpo = EasingUtil.Ramp, EasingUtil.Hash, EasingUtil.Window, EasingUtil.OutExpo

local SPIKES = 34
local BOLTS = 12
local BOLT_RATE = 14
local CLOSED = { 1, 1, 1, 1, 1, 1 }

-- Each shockwave: delay, life, reach (times the view radius), tilt x, tilt y, width.
local SPIKE_NEAREST = 0.3 -- How far a spike may fly toward the camera, of its distance.
local SHOCKWAVES = {
	{ 0.00, 0.75, 1.5, 0.05, 0.1, 5 },
	{ 0.05, 0.95, 1.25, 1.02, 0.25, 4 },
	{ 0.12, 1.0, 1.35, 0.7, 1.0, 3 },
	{ 0.2, 1.1, 1.3, -0.8, 0.8, 2.4 },
	{ 0.32, 1.15, 1.45, 0.2, -0.35, 2 },
	{ 0.46, 1.2, 1.2, -1.05, -0.4, 1.6 },
}

local ExplosionPresenter = {}
ExplosionPresenter.__index = ExplosionPresenter

function ExplosionPresenter.new(rig: BasePart)
	local white = ColorSequence.new(Colors.White)
	local violet = ColorSequence.new(Colors.Violet)
	local magenta = ColorSequence.new(Colors.Magenta)
	local lavender = ColorSequence.new(Colors.Lavender)
	local spikes, bolts, waves = {}, {}, {}
	for i = 1, SPIKES do
		local z = hash(i * 1.7) * 1.5 - 0.7
		local angle = i / SPIKES * math.pi * 2 + hash(i) * 0.3
		local dir = Vector3.new(math.cos(angle), math.sin(angle), z).Unit
		spikes[i] = {
			Dir = dir,
			Length = 0.55 + 1.15 * hash(i * 2.3) ^ 2,
			Width = 0.9 + 3.6 * hash(i * 3.1) ^ 3,
			Delay = hash(i * 4.7) * 0.12,
			Sprite = SpriteFactory.Sprite(
				rig,
				TextureConfig.Streak,
				14,
				if i % 3 == 0 then white elseif i % 3 == 1 then lavender else magenta
			),
		}
	end
	for i = 1, BOLTS do
		bolts[i] = SpriteFactory.Sprite(
			rig,
			TextureConfig.Bolts[(i - 1) % #TextureConfig.Bolts + 1],
			24,
			if i % 3 == 0 then white elseif i % 3 == 1 then magenta else lavender
		)
	end
	for i, spec in SHOCKWAVES do
		waves[i] = {
			Spec = spec,
			Ring = SpriteFactory.Ring(rig, TextureConfig.Line, 8, if i % 2 == 1 then lavender else magenta, CLOSED),
		}
	end
	return setmetatable({
		Wash = SpriteFactory.Sprite(rig, TextureConfig.Glow, 26, violet),
		WashDeep = SpriteFactory.Sprite(rig, TextureConfig.Glow, 26, ColorSequence.new(Color3.fromRGB(70, 10, 190))),
		Sheets = SpriteFactory.Sprite(rig, TextureConfig.LightSheets, 26, violet),
		SheetsHot = SpriteFactory.Sprite(rig, TextureConfig.LightSheets, 26, magenta),
		Burst = SpriteFactory.Sprite(rig, TextureConfig.BurstCore, 28, white),
		BurstWide = SpriteFactory.Sprite(rig, TextureConfig.BurstCore, 28, lavender),
		BurstTint = SpriteFactory.Sprite(rig, TextureConfig.BurstCore, 28, magenta),
		Halo = SpriteFactory.Sprite(rig, TextureConfig.FlowRing, 26, lavender),
		Core = SpriteFactory.Sprite(rig, TextureConfig.Glow, 30, white),
		Flare = SpriteFactory.Sprite(rig, TextureConfig.Streak, 30, white),
		GroundWave = SpriteFactory.Ring(rig, TextureConfig.Line, 0, violet, CLOSED),
		Spikes = spikes,
		Bolts = bolts,
		Waves = waves,
	}, ExplosionPresenter)
end

function ExplosionPresenter:Update(t: number, view)
	local R = view.Radius
	local s = t - Config.Burst
	local zero = Vector3.zero
	local on = if s >= 0 then 1 else 0

	-- `grow` jumps to 90 percent in about a quarter second, then creeps.
	local grow = outExpo(ramp(s, 0, 1.6), 9)
	local creep = 1 + math.max(s, 0) * 0.12

	self.Wash:Quad(view, zero, R * 2.3 * grow, R * 2.3 * grow, 0, on * (1 - ramp(s, 0.15, 1.9)) ^ 1.6 * 0.4)
	-- The deep wash is full size from the first frame, so violet reaches every
	-- corner the moment the white flash lets go.
	local flood = on * ((1 - ramp(s, 0.4, 2.6)) ^ 1.4 * 0.45 + (1 - ramp(s, 0.05, 0.9)) ^ 1.5 * 0.9)
	self.WashDeep:Quad(view, zero, R * 4.4, R * 4.4, 0, flood)
	self.Sheets:Quad(
		view,
		zero,
		R * 1.9 * grow * creep,
		R * 1.9 * grow * creep,
		s * 0.1,
		on * (1 - ramp(s, 0.1, 1.7)) ^ 1.5 * 0.55
	)
	self.SheetsHot:Quad(
		view,
		zero,
		R * 1.5 * grow * creep,
		R * 1.5 * grow * creep,
		2 - s * 0.14,
		on * (1 - ramp(s, 0.05, 1.2)) ^ 1.5 * 0.3
	)
	self.Burst:Quad(
		view,
		zero,
		R * 1.35 * grow * creep,
		R * 1.35 * grow * creep,
		0.3,
		on * (1 - ramp(s, 0.12, 1.0)) ^ 1.8 * 0.9
	)
	self.BurstWide:Quad(
		view,
		zero,
		R * 1.9 * grow * creep,
		R * 1.9 * grow * creep,
		1.4 + s * 0.05,
		on * (1 - ramp(s, 0.2, 1.4)) ^ 1.6 * 0.5
	)
	self.BurstTint:Quad(
		view,
		zero,
		R * 1.1 * grow * creep,
		R * 1.1 * grow * creep,
		2.6 - s * 0.07,
		on * (1 - ramp(s, 0.3, 1.8)) ^ 1.5 * 0.7
	)
	self.Halo:Quad(
		view,
		zero,
		R * 1.05 * grow * creep,
		R * 1.05 * grow * creep,
		-s * 0.9,
		on * window(s, 0, 0.12, 0.5, 1.7) * 0.4
	)

	local core = 0.22 * grow * (1 - 0.65 * ramp(s, 0.2, 1.5))
	self.Core:Quad(view, zero, R * core, R * core, 0, on * (1 - ramp(s, 0.25, 1.7)) ^ 1.4 * 1.6)
	self.Flare:Quad(
		view,
		zero,
		R * 1.4 * grow,
		2.6 * (1 - ramp(s, 0, 1.1)) + 0.2,
		0,
		on * (1 - ramp(s, 0.1, 1.2)) * 1.4
	)

	for _, spike in self.Spikes do
		local life = ramp(s, spike.Delay, spike.Delay + 1.0)
		local head = R * spike.Length * outExpo(life, 7)
		local tail = head * 0.9 * EasingUtil.Smooth(ramp(life, 0.12, 1)) -- The tail chases the head.
		-- A spike that flew into the lens would be clipped to a blunt bar.
		local dir = spike.Dir
		local near = SPIKE_NEAREST * view.EyeDistance / (R * spike.Length)
		dir = Vector3.new(dir.X, dir.Y, math.clamp(dir.Z, -near, near))
		spike.Sprite:Line(
			view,
			dir * tail,
			dir * head,
			spike.Width * (1 - life * 0.6),
			spike.Width * 0.3,
			if life > 0 and life < 1 then (1 - life) ^ 0.8 * 1.5 else 0
		)
	end

	local step = math.floor(t * BOLT_RATE)
	local boltFade = on * (1 - ramp(s, 0.5, 1.5)) * (1 - 0.6 * (t * BOLT_RATE - step))
	for i, bolt in self.Bolts do
		local seed = step * 13 + i * 7.7
		if boltFade > 0.02 and hash(seed) > 0.3 then
			local angle = i / BOLTS * math.pi * 2 + hash(seed + 1) * 0.8
			local dir = view.Right * math.cos(angle) + view.Up * math.sin(angle)
			local from = R * 0.3 * hash(seed + 2) * grow
			local to = from + R * (0.5 + 0.6 * hash(seed + 3)) * grow
			local width = (to - from) * 0.32
			bolt:Line(view, dir * from, dir * to, width, width, boltFade * 1.6)
		else
			bolt:Hide()
		end
	end

	for i, wave in self.Waves do
		local spec = wave.Spec
		local life = ramp(s, spec[1], spec[1] + spec[2])
		local radius = R * spec[3] * outExpo(life, 3.5)
		local bright = if life > 0 and life < 1 then (1 - life) ^ 1.3 * 1.5 else 0
		wave.Ring:Draw(
			view,
			CFrame.Angles(spec[4] + s * 0.15, spec[5] + s * 0.2, 0),
			radius + 0.5,
			spec[6] * (1.2 - 0.9 * life),
			s * 1.5 + i,
			bright
		)
	end

	local ground = ramp(s, 0.06, 1.3)
	self.GroundWave:Draw(
		view,
		CFrame.new(0, -view.Height + 0.6, 0) * CFrame.Angles(math.pi / 2, 0, 0),
		R * 2 * outExpo(ground, 3) + 0.5,
		4 * (1 - ground) + 0.5,
		s,
		if ground > 0 and ground < 1 then (1 - ground) * 1 else 0
	)
end

return ExplosionPresenter
