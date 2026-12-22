--!strict
-- The clash: two-colour light sheets, lightning, unstable waves, then the
-- implosion into one tiny core and a held breath before the burst.

local EasingUtil = require(script.Parent.EasingUtil)
local SpriteFactory = require(script.Parent.SpriteFactory)
local TextureConfig = require(script.Parent.TextureConfig)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors
local ramp, smooth, hash, window = EasingUtil.Ramp, EasingUtil.Smooth, EasingUtil.Hash, EasingUtil.Window

local BOLTS = 14
local WAVES = 4
local BOLT_RATE = 17 -- New lightning paths per second.
local CLOSED = { 1, 1, 1, 1, 1, 1 }

local CollisionPresenter = {}
CollisionPresenter.__index = CollisionPresenter

function CollisionPresenter.new(rig: BasePart)
	local split = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Colors.Crimson),
		ColorSequenceKeypoint.new(0.42, Colors.Magenta),
		ColorSequenceKeypoint.new(0.5, Colors.White),
		ColorSequenceKeypoint.new(0.58, Colors.Violet),
		ColorSequenceKeypoint.new(1, Colors.Electric),
	})
	local boltColors = { Colors.Ember, Colors.Ice, Colors.Lavender, Colors.White }
	local bolts, waves = {}, {}
	for i = 1, BOLTS do
		bolts[i] = SpriteFactory.Sprite(
			rig,
			TextureConfig.Bolts[(i - 1) % #TextureConfig.Bolts + 1],
			14,
			ColorSequence.new(boltColors[(i - 1) % #boltColors + 1])
		)
	end
	for i = 1, WAVES do
		waves[i] = SpriteFactory.Ring(
			rig,
			TextureConfig.Line,
			0,
			ColorSequence.new(if i % 2 == 0 then Colors.Violet else Colors.Lavender),
			CLOSED
		)
	end
	local white = ColorSequence.new(Colors.White)
	return setmetatable({
		SheetsA = SpriteFactory.Sprite(rig, TextureConfig.LightSheets, 20, split),
		SheetsB = SpriteFactory.Sprite(rig, TextureConfig.LightSheets, 20, split),
		Wash = SpriteFactory.Sprite(rig, TextureConfig.Glow, 20, split),
		Hot = SpriteFactory.Sprite(rig, TextureConfig.Glow, 22, white),
		Spikes = SpriteFactory.Sprite(rig, TextureConfig.BurstCore, 22, ColorSequence.new(Colors.Lavender)),
		Inrush = SpriteFactory.Sprite(rig, TextureConfig.Filaments, 22, ColorSequence.new(Colors.Magenta)),
		Core = SpriteFactory.Sprite(rig, TextureConfig.Glow, 24, white),
		Flare = SpriteFactory.Sprite(rig, TextureConfig.Streak, 24, white),
		FlareTall = SpriteFactory.Sprite(rig, TextureConfig.Streak, 24, ColorSequence.new(Colors.Lavender)),
		Bolts = bolts,
		Waves = waves,
	}, CollisionPresenter)
end

function CollisionPresenter:Update(t: number, view)
	local R = view.Radius
	local hit = Config.Impact
	local active = window(t, hit - 0.03, hit + 0.1, Config.Compress, Config.Core)
	local flicker = 1 + 0.18 * math.sin(t * 47) + 0.12 * math.sin(t * 83)
	local strain = ramp(t, hit, Config.Compress)
	local shrink = 1 - smooth(ramp(t, Config.Compress, Config.Core))
	local zero = Vector3.zero

	local sheet = R * (0.85 + 0.35 * strain) * (0.15 + 0.85 * shrink)
	self.SheetsA:Quad(view, zero, sheet, sheet, 0.1 * math.sin(t * 5), active * flicker * 0.55)
	self.SheetsB:Quad(view, zero, sheet * 1.25, sheet * 0.9, math.pi * 0.04 - 0.14 * math.sin(t * 7), active * 0.25)
	self.Wash:Quad(view, zero, R * 1.5 * shrink, R * 1.1 * shrink, 0, active * 0.12)
	self.Hot:Quad(view, zero, 9 * (0.5 + 0.7 * strain) * shrink, 13 * shrink, 0, active * flicker * 0.9)
	self.Spikes:Quad(view, zero, R * 0.55 * shrink, R * 0.55 * shrink, math.floor(t * 14) * 1.3, active * 0.4)

	-- Everything is drawn into the core.
	local pull = ramp(t, Config.Compress - 0.15, Config.Core + 0.05)
	local inrush = window(t, Config.Compress - 0.15, Config.Compress + 0.1, Config.Core - 0.1, Config.Core + 0.06)
	local pulled = R * 1.3 * (1 - EasingUtil.InExpo(pull, 3)) + 1
	self.Inrush:Quad(view, zero, pulled, pulled, t * 2, inrush * 1.6)

	-- The held breath: one trembling point of light and two hairline flares.
	local breath = window(t, Config.Compress + 0.12, Config.Core, Config.Burst - 0.01, Config.Burst + 0.02)
	local tremble = 1 + 0.2 * math.sin(t * 120)
	local swell = 1 + 0.8 * ramp(t, Config.Core, Config.Burst) ^ 3
	self.Core:Quad(view, zero, 4.2 * tremble * swell, 4.2 * tremble * swell, 0, breath * 3)
	self.Flare:Quad(view, zero, R * 0.75 * swell, 0.45 * tremble, 0, breath * 3)
	self.FlareTall:Quad(view, zero, R * 0.22 * swell, 0.4 * tremble, math.pi / 2, breath * 2.4)

	local step = math.floor(t * BOLT_RATE)
	local fade = 1 - 0.55 * (t * BOLT_RATE - step)
	for i, bolt in self.Bolts do
		local seed = step * 17 + i * 5.3
		if active > 0 and hash(seed) > 0.25 then
			local angle = hash(seed + 1) * math.pi * 2
			local start = hash(seed + 2) * 5
			local length = R * (0.3 + 0.75 * hash(seed + 3)) * shrink
			local dir = view.Right * math.cos(angle) + view.Up * math.sin(angle)
			local width = length * (0.22 + 0.16 * hash(seed + 4))
			bolt:Line(view, dir * start, dir * (start + length), width, width, active * fade * 1.8)
		else
			bolt:Hide()
		end
	end

	for i, wave in self.Waves do
		local life = ((t - hit) * 2.3 + i / WAVES) % 1
		local frame = CFrame.Angles(0.5 * math.sin(i * 2.1), 0.9 * math.cos(i * 1.7), i)
		wave:Draw(
			view,
			frame,
			(4 + 30 * EasingUtil.OutCubic(life)) * shrink,
			1.6 * (1 - life) + 0.3,
			t * 9 + i,
			active * (1 - life) * 1.1,
			0.12
		)
	end
end

return CollisionPresenter
