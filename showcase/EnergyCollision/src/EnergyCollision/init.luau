--!strict
-- Energy Collision: a crimson and an electric orb charge, collide, compress
-- and burst. Client-side, looping, built once and reused every loop.
--
--   local effect = EnergyCollision.new({ Origin = CFrame.new(0, 24, 0) })
--   effect:Play()     -- starts, or resumes after Stop
--   effect:Stop()     -- pauses, hides everything, gives the camera back
--   effect:Reset()    -- back to 0 seconds; keeps playing if it was
--   effect:Destroy()  -- removes every instance and connection
--
-- The clash happens at Origin. Orbs sit on its X axis; the camera is on +Z.

local RunService = game:GetService("RunService")

local AftermathPresenter = require(script.AftermathPresenter)
local ChargePresenter = require(script.ChargePresenter)
local CollisionPresenter = require(script.CollisionPresenter)
local ExplosionPresenter = require(script.ExplosionPresenter)
local FragmentPresenter = require(script.FragmentPresenter)
local ParticlePresenter = require(script.ParticlePresenter)
local ScreenPresenter = require(script.ScreenPresenter)
local Config = require(script.TimelineConfig)

export type Options = {
	Origin: CFrame?, -- Centre of the clash. Default: 24 studs above the world origin.
	Height: number?, -- Distance from Origin down to the ground. Default 24.
	Parent: Instance?, -- Default workspace.
	CinematicCamera: boolean?, -- Drive the player's camera. Default true.
	DimWorld: boolean?, -- Black night while playing. Default true.
	Looped: boolean?, -- Default true.
}

local MAX_STEP = 1 / 10 -- A long hitch slows the effect instead of skipping the burst.

local EnergyCollision = {}
EnergyCollision.__index = EnergyCollision

function EnergyCollision.new(options: Options?)
	local given: Options = options or {}
	local settings = {
		CinematicCamera = given.CinematicCamera ~= false,
		DimWorld = given.DimWorld ~= false,
	}
	local rig = Instance.new("Part")
	rig.Name = "EnergyCollision"
	rig.Anchored = true
	rig.CanCollide = false
	rig.CanQuery = false
	rig.CanTouch = false
	rig.Transparency = 1
	rig.Size = Vector3.one
	rig.CFrame = given.Origin or CFrame.new(0, 24, 0)

	local screen = ScreenPresenter.new(settings)
	local view = {
		Origin = rig.CFrame,
		Height = given.Height or 24,
		Right = Vector3.xAxis,
		Up = Vector3.yAxis,
		Eye = Vector3.new(0, 0, 45),
		EyeDistance = 45,
		Lift = 0,
	}
	screen:Measure(view)

	local emitters: { ParticleEmitter } = {}
	local charge = ChargePresenter.new(rig)
	local self = setmetatable({
		Rig = rig,
		Time = 0,
		TimeScale = 1,
		Looped = given.Looped ~= false,
		Emitters = emitters,
		_view = view,
		_screen = screen,
		_particles = ParticlePresenter.new(rig, charge.Orbs, emitters, view),
		_layers = {
			charge,
			CollisionPresenter.new(rig),
			ExplosionPresenter.new(rig),
			AftermathPresenter.new(rig),
			FragmentPresenter.new(rig),
		},
		_connection = nil :: RBXScriptConnection?,
		_holdAt = nil :: number?,
		_destroyed = false,
	}, EnergyCollision)
	rig.Parent = given.Parent or workspace
	return self
end

function EnergyCollision:_render(t: number)
	local view = self._view
	self._screen:Measure(view)
	self._screen:Update(t, view)
	local camera = workspace.CurrentCamera.CFrame
	view.Eye = view.Origin:PointToObjectSpace(camera.Position)
	view.EyeDistance = math.max((camera.Position - view.Origin.Position).Magnitude, 1)
	view.Right = view.Origin:VectorToObjectSpace(camera.RightVector)
	view.Up = view.Origin:VectorToObjectSpace(camera.UpVector)
	for _, layer in self._layers do
		layer:Update(t, view)
	end
end

function EnergyCollision:_step(dt: number)
	local from = self.Time
	local to = from + math.min(dt, MAX_STEP) * self.TimeScale
	local hold = self._holdAt
	if hold and from <= hold and to >= hold then
		to = hold
		self:SetTimeScale(0)
	end
	if to >= Config.Duration then
		self._particles:Update(from, Config.Duration)
		if not self.Looped then
			self:Stop()
			self.Time = 0
			return
		end
		to -= Config.Duration
		from = -1
	end
	self.Time = to
	if to ~= from then
		self._particles:Update(from, to)
	end
	self:_render(to)
end

function EnergyCollision:Play()
	assert(not self._destroyed, "EnergyCollision: Play after Destroy")
	if self._connection then
		return
	end
	self._screen:Take()
	-- The first cue window has to include time 0.
	self._particles:Update(if self.Time == 0 then -1 else self.Time, self.Time)
	self._connection = RunService.PreRender:Connect(function(dt)
		self:_step(dt)
	end)
end

function EnergyCollision:Stop()
	if not self._connection then
		return
	end
	self._connection:Disconnect()
	self._connection = nil
	for _, emitter in self.Emitters do
		emitter.Enabled = false
		emitter:Clear()
	end
	for _, layer in self._layers do
		layer:Update(-1, self._view) -- Before the start, every layer is hidden.
	end
	self._screen:Release()
end

function EnergyCollision:Reset()
	self.Time = 0
	self._holdAt = nil
	self:SetTimeScale(1)
	for _, emitter in self.Emitters do
		emitter:Clear()
	end
	if self._connection then
		self:_render(0)
	end
end

function EnergyCollision:SetTimeScale(scale: number)
	self.TimeScale = scale
	for _, emitter in self.Emitters do
		emitter.TimeScale = math.clamp(scale, 0, 1)
	end
end

-- Plays up to `t`, then freezes there with its particles, for review.
-- Call with nil to carry on.
function EnergyCollision:HoldAt(t: number?)
	self._holdAt = t
	self:SetTimeScale(1)
end

function EnergyCollision:Destroy()
	if self._destroyed then
		return
	end
	self:Stop()
	self._destroyed = true
	self.Rig:Destroy()
	table.clear(self._layers)
	table.clear(self.Emitters)
end

return EnergyCollision
