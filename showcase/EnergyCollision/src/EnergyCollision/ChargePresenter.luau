--!strict
-- The two orbs: formation, exponential rush, resistance, and the collapse.

local EasingUtil = require(script.Parent.EasingUtil)
local SpriteFactory = require(script.Parent.SpriteFactory)
local TextureConfig = require(script.Parent.TextureConfig)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors
local ramp, smooth, lerp = EasingUtil.Ramp, EasingUtil.Smooth, EasingUtil.Lerp

local COMET = { 1, 0.45, 0.12, 0, 0, 0.55 }
local STREAKS = 9

-- Pitch and yaw of each orbit; none is edge-on to the camera.
local RING_TILTS = { Vector2.new(1.1, 0.4), Vector2.new(-0.9, 0.7), Vector2.new(0.4, 1.1) }

local ChargePresenter = {}
ChargePresenter.__index = ChargePresenter

local function orbOffset(t: number): number
	local spread, contact = Config.OrbSpread, Config.OrbRadius * 0.9
	if t < Config.Accelerate then
		return spread + 2.5 * smooth(ramp(t, 0.8, Config.Accelerate)) -- Pull back before the rush.
	elseif t < Config.Impact then
		return lerp(spread + 2.5, contact, EasingUtil.InExpo(ramp(t, Config.Accelerate, Config.Impact), 5))
	end
	-- Resistance: a damped bounce plus a fast tremble while the gap closes.
	local since = t - Config.Impact
	local push = contact * (1 - 0.4 * ramp(t, Config.Impact, Config.Compress))
	local held = push + 3 * math.exp(-6 * since) * math.sin(20 * since) + 0.3 * math.sin(63 * since)
	return held * (1 - smooth(ramp(t, Config.Compress, Config.Core)))
end

local function newOrb(rig: BasePart, side: number, deep: Color3, hot: Color3, counter: Color3)
	local r = Config.OrbRadius
	local body, pale = ColorSequence.new(deep), ColorSequence.new(hot)
	local core = Instance.new("Part")
	core.Name = "OrbCore"
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.SmoothPlastic
	core.Color = deep:Lerp(Color3.new(), 0.97)
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Transparency = 1
	core.Parent = rig

	local light = Instance.new("PointLight")
	light.Color = deep
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = core

	local rings = {}
	for i = 1, 3 do
		rings[i] = SpriteFactory.Ring(rig, TextureConfig.Line, 0, if i == 2 then pale else body, COMET)
	end
	local streaks = {}
	for i = 1, STREAKS do
		streaks[i] = SpriteFactory.Sprite(rig, TextureConfig.Streak, r, if i % 3 == 0 then pale else body)
	end
	return {
		Side = side,
		Core = core,
		Light = light,
		Halo = SpriteFactory.Sprite(rig, TextureConfig.Glow, -2, body),
		Cracks = SpriteFactory.Sprite(rig, TextureConfig.OrbCracks, r * 1.2, body),
		CracksHot = SpriteFactory.Sprite(rig, TextureConfig.OrbCracks, r * 1.25, ColorSequence.new(counter)),
		Flow = SpriteFactory.Sprite(rig, TextureConfig.FlowRing, r * 1.1, pale),
		FlowOuter = SpriteFactory.Sprite(rig, TextureConfig.FlowRing, r * 1.1, body),
		Lens = SpriteFactory.Sprite(rig, TextureConfig.Streak, r * 1.3, pale),
		Rings = rings,
		Streaks = streaks,
	}
end

function ChargePresenter.new(rig: BasePart)
	return setmetatable({
		Orbs = {
			newOrb(rig, -1, Colors.Crimson, Colors.Ember, Colors.Ice),
			newOrb(rig, 1, Colors.Electric, Colors.Ice, Colors.Ember),
		},
		Seam = SpriteFactory.Sprite(rig, TextureConfig.Streak, 12, ColorSequence.new(Colors.White)),
	}, ChargePresenter)
end

function ChargePresenter:Update(t: number, view)
	local alive = t > 0.05 and t < Config.Core
	local form = EasingUtil.OutBack(ramp(t, 0.05, 1.3), 0.9)
	local rush = EasingUtil.InExpo(ramp(t, Config.Accelerate, Config.Impact), 4)
	local collapse = smooth(ramp(t, Config.Compress, Config.Core))
	local heat = ramp(t, 0.05, 1.4) * (1 + 0.16 * math.sin(7 * t + 2.6 * t * t)) * (1 + rush * 0.9)
	local offset = orbOffset(t)
	local spin = 0.7 * t + 0.22 * t * t * t
	local squash = if t > Config.Impact then 0.14 * math.exp(-3 * (t - Config.Impact)) else -0.12 * rush
	local r = Config.OrbRadius * math.max(form, 0) * (1 - 0.92 * collapse)

	for index, orb in self.Orbs do
		local side = orb.Side
		local center = Vector3.new(side * offset, math.sin(t * 2.1 + index) * 0.4 * (1 - rush), 0)
		local glow = if alive then heat else 0
		local half = r / 0.52 -- The orb rim sits at 52 percent of its texture.

		if alive then
			orb.Core.Transparency = 0
			orb.Core.Size = Vector3.one * math.max(r * 1.7, 0.05)
			orb.Core.CFrame = view.Origin * CFrame.new(center)
		else
			orb.Core.Transparency = 1
		end
		orb.Light.Brightness = glow * 1.2

		orb.Halo:Quad(view, center, r * 3.4, r * 3.4, 0, glow * 0.3)
		orb.Cracks:Quad(view, center, half * (1 - squash), half * (1 + squash), side * spin * 0.35, glow * 2)
		orb.CracksHot:Quad(view, center, half * 0.86, half * 0.86, -side * spin * 0.5 + 1.7, glow * 0.8)
		orb.Flow:Quad(view, center, half * 0.88, half * 0.88, -side * spin, glow * 1.5)
		orb.FlowOuter:Quad(view, center, half * 1.08, half * 1.0, side * spin * 1.4 + 2, glow * 0.9)

		-- Horizontal flare that reaches outward, away from the seam.
		local reach = r * (2.2 + heat * 0.9)
		orb.Lens:Line(
			view,
			center + Vector3.new(side * r * 0.75, 0, 0),
			center + Vector3.new(side * (r * 0.75 + reach), 0, 0),
			r * 0.55,
			0.1,
			glow * 2.4
		)

		for i, ring in orb.Rings do
			local tilt = CFrame.Angles(RING_TILTS[i].X, side * RING_TILTS[i].Y, 0)
			ring:Draw(
				view,
				CFrame.new(center) * tilt,
				r * (1.25 + i * 0.17),
				r * 0.13,
				side * (spin * (1.6 + i * 0.4) + i * 2),
				glow * 2.2
			)
		end

		-- Speed streaks trail behind the orb during the rush.
		local trail = if t < Config.Impact then rush ^ 0.6 else math.max(0, 1 - (t - Config.Impact) * 5)
		for i, streak in orb.Streaks do
			local lane = i / STREAKS * math.pi * 2 + 0.4
			local lane3 = Vector3.new(0, math.sin(lane), math.cos(lane))
				* r
				* (0.35 + 0.65 * EasingUtil.Hash(i + index * 20))
			local head = center + lane3
			local length = r * (1.5 + 3.5 * EasingUtil.Hash(i * 3 + index)) * trail
			streak:Line(
				view,
				head,
				head + Vector3.new(side * length, 0, 0),
				r * 0.22,
				0.05,
				if alive then trail * 2.4 else 0
			)
		end
	end

	local seam = if alive then ramp(t, 0.5, 1.6) * (0.7 + rush * 2) * (1 + 0.25 * math.sin(t * 31)) else 0
	local tall = view.HalfHeight * (0.7 + 0.7 * rush)
	self.Seam:Quad(view, Vector3.zero, tall, 0.35 + rush * 1.1, math.pi / 2, seam * (1 - collapse))
end

return ChargePresenter
