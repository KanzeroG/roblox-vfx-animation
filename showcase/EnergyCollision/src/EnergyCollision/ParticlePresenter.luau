--!strict
-- Loose matter: inflow, sparks, embers, smoke and out-of-focus motes.
-- Every lifetime ends before the loop does, except the steady ambient dust.

local TextureConfig = require(script.Parent.TextureConfig)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors

local ParticlePresenter = {}
ParticlePresenter.__index = ParticlePresenter

local function curve(points: { { number } }): NumberSequence
	local keys = table.create(#points)
	for i, point in points do
		keys[i] = NumberSequenceKeypoint.new(point[1], point[2], point[3] or 0)
	end
	return NumberSequence.new(keys)
end

local function newEmitter(parent: Instance, name: string, properties: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	for key, value in properties do
		(emitter :: any)[key] = value
	end
	emitter.Parent = parent
	return emitter
end

local function newVolume(rig: BasePart, name: string, offset: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = rig.CFrame * CFrame.new(offset)
	part.Parent = rig
	return part
end

function ParticlePresenter.new(rig: BasePart, orbs, emitters: { ParticleEmitter }, view)
	local windows, cues = {}, {}
	local function during(emitter: ParticleEmitter, from: number, to: number)
		table.insert(emitters, emitter)
		table.insert(windows, { Emitter = emitter, From = from, To = to })
	end
	local function burst(emitter: ParticleEmitter, at: number, count: number)
		table.insert(emitters, emitter)
		table.insert(cues, { Emitter = emitter, At = at, Count = count })
	end

	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = rig
	local spray = Vector2.new(180, 180)
	local fadeOut = curve({ { 0, 0 }, { 0.6, 0.1 }, { 1, 1 } })
	local fadeBoth = curve({ { 0, 1 }, { 0.15, 0.1 }, { 0.6, 0.3 }, { 1, 1 } })

	for _, orb in orbs do
		local deep = if orb.Side < 0 then Colors.Crimson else Colors.Electric
		local hot = if orb.Side < 0 then Colors.Ember else Colors.Ice
		local tint = ColorSequence.new(hot, deep)
		local shell = newVolume(rig, "InflowShell", Vector3.new(orb.Side * Config.OrbSpread, 0, 0), Vector3.one * 44)
		during(
			newEmitter(shell, "Inflow", {
				Texture = TextureConfig.Spark,
				Color = tint,
				Brightness = 1.6,
				Rate = 130,
				Lifetime = NumberRange.new(0.7, 1),
				Speed = NumberRange.new(14, 19),
				Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Size = curve({ { 0, 0.6, 0.3 }, { 1, 2.4, 0.8 } }),
				Transparency = curve({ { 0, 1 }, { 0.5, 0.2 }, { 1, 0.6 } }),
			}),
			0.1,
			1.7
		)

		during(
			newEmitter(orb.Core, "OrbSparks", {
				Texture = TextureConfig.Spark,
				Color = tint,
				Brightness = 2,
				Rate = 110,
				Lifetime = NumberRange.new(0.35, 0.8),
				Speed = NumberRange.new(18, 48),
				Drag = 2,
				SpreadAngle = spray,
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Size = curve({ { 0, 1.8, 0.8 }, { 1, 0.2 } }),
				Transparency = fadeOut,
				ZOffset = 9,
			}),
			0.7,
			2.9
		)
		during(
			newEmitter(orb.Core, "OrbMotes", {
				Texture = TextureConfig.Glow,
				Color = tint,
				Brightness = 1.6,
				Rate = 80,
				Lifetime = NumberRange.new(0.5, 1.2),
				Speed = NumberRange.new(8, 26),
				Drag = 1.5,
				SpreadAngle = spray,
				Size = curve({ { 0, 0.55, 0.3 }, { 1, 0 } }),
				ZOffset = 9,
			}),
			0.4,
			2.9
		)
	end

	local clash = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Colors.White),
		ColorSequenceKeypoint.new(0.4, Colors.Lavender),
		ColorSequenceKeypoint.new(1, Colors.Violet),
	})
	during(
		newEmitter(center, "ClashSparks", {
			Texture = TextureConfig.Spark,
			Color = clash,
			Brightness = 2.4,
			Rate = 420,
			Lifetime = NumberRange.new(0.25, 0.55),
			Speed = NumberRange.new(50, 150),
			Drag = 3,
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = curve({ { 0, 3.4, 1.4 }, { 1, 0.3 } }),
			Transparency = fadeOut,
			ZOffset = 12,
		}),
		Config.Impact,
		Config.Compress
	)

	local streaks = {
		Texture = TextureConfig.Spark,
		Color = clash,
		Brightness = 2,
		Lifetime = NumberRange.new(0.5, 1.3),
		Speed = NumberRange.new(90, 330),
		Drag = 2.6,
		SpreadAngle = spray,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = curve({ { 0, 8, 4 }, { 0.5, 4, 1.5 }, { 1, 0.4 } }),
		Transparency = fadeOut,
		ZOffset = 10,
	}
	burst(newEmitter(center, "BurstStreaks", streaks), Config.Burst, 260)
	streaks.Color = ColorSequence.new(Colors.White, Colors.Magenta)
	streaks.Speed = NumberRange.new(50, 200)
	burst(newEmitter(center, "BurstStreaksPink", streaks), Config.Burst + 0.06, 170)

	burst(
		newEmitter(center, "Grains", {
			Texture = TextureConfig.Glow,
			Color = clash,
			Brightness = 2.4,
			Lifetime = NumberRange.new(1.2, 3),
			Speed = NumberRange.new(20, 190),
			Drag = 2.4,
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Size = curve({ { 0, 1.1, 0.6 }, { 0.5, 0.6, 0.3 }, { 1, 0 } }),
			ZOffset = 8,
		}),
		Config.Burst + 0.03,
		320
	)
	burst(
		newEmitter(center, "Embers", {
			Texture = TextureConfig.Glow,
			Color = ColorSequence.new(Colors.Magenta, Colors.Violet),
			Brightness = 2,
			Lifetime = NumberRange.new(1.8, 3.1),
			Speed = NumberRange.new(8, 95),
			Drag = 1.6,
			Acceleration = Vector3.new(0, 2.5, 0),
			SpreadAngle = spray,
			Size = curve({ { 0, 0 }, { 0.1, 0.9, 0.5 }, { 0.7, 0.6, 0.3 }, { 1, 0 } }),
			ZOffset = 8,
		}),
		Config.Burst + 0.35,
		190
	)

	local cloud = newVolume(rig, "SmokeVolume", Vector3.zero, Vector3.new(46, 16, 14))
	burst(
		newEmitter(cloud, "SilkSmoke", {
			Texture = TextureConfig.SmokeSilk,
			FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
			FlipbookMode = Enum.ParticleFlipbookMode.Loop,
			FlipbookFramerate = NumberRange.new(0),
			FlipbookStartRandom = true,
			Color = ColorSequence.new(Colors.Magenta, Colors.Violet),
			Brightness = 0.55,
			ZOffset = 14,
			Lifetime = NumberRange.new(2.4, 3.2),
			Speed = NumberRange.new(2, 7),
			SpreadAngle = spray,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-14, 14),
			Size = curve({ { 0, 14, 4 }, { 1, 36, 8 } }),
			Transparency = curve({ { 0, 1 }, { 0.25, 0.45 }, { 0.6, 0.6 }, { 1, 1 } }),
		}),
		Config.Burst + 0.3,
		16
	)

	-- Motes between the camera and the clash read as an out-of-focus foreground.
	local near = newVolume(rig, "Foreground", Vector3.new(0, 0, view.Distance * 0.55), Vector3.new(44, 24, 6))
	burst(
		newEmitter(near, "Bokeh", {
			Texture = TextureConfig.Bokeh,
			Color = ColorSequence.new(Colors.Violet, Colors.Magenta),
			Brightness = 0.64,
			Lifetime = NumberRange.new(1, 2.6),
			Speed = NumberRange.new(1, 6),
			SpreadAngle = spray,
			Size = curve({ { 0, 1.2, 0.8 }, { 1, 2.6, 1.4 } }),
			Transparency = curve({ { 0, 1 }, { 0.12, 0.55 }, { 0.5, 0.72 }, { 1, 1 } }),
		}),
		Config.Burst + 0.04,
		34
	)

	-- Constant and slow, so it crosses the loop seam unchanged.
	local air = newVolume(rig, "Air", Vector3.new(0, 0, 4), Vector3.new(110, 44, 50))
	during(
		newEmitter(air, "Dust", {
			Texture = TextureConfig.Glow,
			Color = ColorSequence.new(Colors.Lavender),
			Brightness = 0.6,
			Rate = 14,
			Lifetime = NumberRange.new(4, 7),
			Speed = NumberRange.new(0.3, 1),
			SpreadAngle = spray,
			Size = NumberSequence.new(0.22),
			Transparency = fadeBoth,
		}),
		-1,
		Config.Duration + 1
	)

	return setmetatable({ Windows = windows, Cues = cues }, ParticlePresenter)
end

-- Fires every cue in (from, to] and switches the rate-based emitters.
function ParticlePresenter:Update(from: number, to: number)
	for _, item in self.Windows do
		local on = to >= item.From and to < item.To
		if item.Emitter.Enabled ~= on then
			item.Emitter.Enabled = on
		end
	end
	for _, cue in self.Cues do
		if from < cue.At and cue.At <= to then
			cue.Emitter:Emit(cue.Count)
		end
	end
end

return ParticlePresenter
