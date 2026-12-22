-- VFX_BIND 2026-12-10
-- Connects R6/R15 AnimationTracks to VFX handles, dynamic tendrils/beams,
-- synchronized hitstop, camera punch/shake, and impact frames, with automatic
-- cleanup whenever an animation ends or is interrupted (stun/cancel).
--
-- Install as a ModuleScript at ReplicatedStorage.VFX.Bind (beside Emit).
--
--   local VFX = require(game.ReplicatedStorage.VFX.Emit)
--   local Bind = require(game.ReplicatedStorage.VFX.Bind)
--
--   local session = Bind.track(track, character, {
--       markers = {
--           Charge = function(value, ctx)
--               ctx:attach(VFXFolder.ChargeAura, "Ground", { sustained = true }, "charge")
--           end,
--           Hit = function(value, ctx)
--               ctx:play(VFXFolder.SlashBurst, ctx:cframe("Root", CFrame.new(0, 0, -4)))
--               ctx:cameraShake(1.6, 12, 0.35)
--               ctx:hitstop(0.06)
--           end,
--       },
--       onStop = function(ctx)
--           -- optional extra teardown; tagged/kept handles are already released
--       end,
--   })

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFX = require(script.Parent:WaitForChild("Emit"))

local Bind = {}

-- Non-drifting rotational camera shake (undo before Camera scripts, apply after).
local activeShakes: { { start: number, fade: number, mag: number, rough: number, seed: number } } = {}
local shakeBound = false
local lastShakeOffset = CFrame.identity
-- Render-step names carry a per-load suffix: a second copy of this module (a
-- plugin VM, a test harness, a stale require) must not unbind this copy's steps.
local STEP_ID = string.sub(game:GetService("HttpService"):GenerateGUID(false), 1, 8)
local SHAKE_UNDO = "VFXBindShakeUndo_" .. STEP_ID
local SHAKE_APPLY = "VFXBindShakeApply_" .. STEP_ID

local function stopShakeLoop()
	if not shakeBound then
		return
	end
	shakeBound = false
	pcall(function()
		RunService:UnbindFromRenderStep(SHAKE_UNDO)
	end)
	pcall(function()
		RunService:UnbindFromRenderStep(SHAKE_APPLY)
	end)
	local cam = workspace.CurrentCamera
	if cam and lastShakeOffset ~= CFrame.identity then
		cam.CFrame = cam.CFrame * lastShakeOffset:Inverse()
		lastShakeOffset = CFrame.identity
	end
end

local function ensureShakeLoop()
	if shakeBound or not RunService:IsClient() then
		return
	end
	shakeBound = true
	RunService:BindToRenderStep(SHAKE_UNDO, Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if cam and lastShakeOffset ~= CFrame.identity then
			cam.CFrame = cam.CFrame * lastShakeOffset:Inverse()
			lastShakeOffset = CFrame.identity
		end
	end)
	RunService:BindToRenderStep(SHAKE_APPLY, Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local now = os.clock()
		local rx, ry, rz = 0, 0, 0
		local kept = {}
		for _, s in activeShakes do
			local elapsed = now - s.start
			if elapsed < s.fade then
				local decay = (1 - elapsed / s.fade) ^ 2
				local amp = math.rad(s.mag) * decay
				local t = elapsed * s.rough + s.seed
				rx += math.noise(t, 1.37) * amp * 2
				ry += math.noise(t, 4.91) * amp * 2
				rz += math.noise(t, 8.23) * amp * 1.4
				table.insert(kept, s)
			end
		end
		activeShakes = kept
		if #activeShakes == 0 then
			lastShakeOffset = CFrame.identity
			stopShakeLoop()
			return
		end
		lastShakeOffset = CFrame.Angles(rx, ry, rz)
		cam.CFrame = cam.CFrame * lastShakeOffset
	end)
end

-- Rotational camera shake gated by distance to `origin` (optional).
function Bind.cameraShake(magnitude: number, roughness: number?, fadeSeconds: number?, origin: Vector3?, maxDistance: number?)
	if not RunService:IsClient() then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local scale = 1
	if origin then
		local dist = (cam.CFrame.Position - origin).Magnitude
		local limit = maxDistance or 250
		if dist >= limit then
			return
		end
		scale = 1 - (dist / limit)
	end
	table.insert(activeShakes, {
		start = os.clock(),
		fade = math.max(fadeSeconds or 0.35, 0.05),
		mag = magnitude * scale,
		rough = roughness or 10,
		seed = math.random() * 100,
	})
	ensureShakeLoop()
end

-- Smooth FOV pulse (positive delta widens FOV, negative punches in) with clean restore.
function Bind.fovPulse(delta: number, inTime: number?, outTime: number?, holdTime: number?)
	if not RunService:IsClient() then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local baseFov = cam:GetAttribute("_VFXBaseFov")
	if typeof(baseFov) ~= "number" then
		baseFov = cam.FieldOfView
		cam:SetAttribute("_VFXBaseFov", baseFov)
	end
	local targetFov = math.clamp(baseFov + delta, 35, 115)
	local tIn = TweenService:Create(
		cam,
		TweenInfo.new(inTime or 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FieldOfView = targetFov }
	)
	tIn:Play()
	tIn.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then
			return
		end
		if holdTime and holdTime > 0 then
			task.wait(holdTime)
		end
		local tOut = TweenService:Create(
			cam,
			TweenInfo.new(outTime or 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ FieldOfView = baseFov }
		)
		tOut:Play()
	end)
end

-- Brief ColorCorrection impact frame ("black" | "white" | "tint"), auto-cleaned.
function Bind.impactFrame(style: string?, duration: number?, tintColor: Color3?)
	if not RunService:IsClient() then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "_VFXImpactFrame"
	if style == "black" then
		cc.Contrast = 2.4
		cc.Saturation = -1
		cc.Brightness = -0.15
	elseif style == "white" then
		cc.Brightness = 0.85
		cc.Saturation = -1
		cc.Contrast = 0.6
	else
		cc.TintColor = tintColor or Color3.fromRGB(190, 120, 255)
		cc.Contrast = 0.35
		cc.Saturation = 0.2
	end
	cc.Parent = Lighting
	local life = math.max(duration or 0.05, 0.016)
	task.delay(life, function()
		if cc.Parent then
			cc:Destroy()
		end
	end)
end

-- Tracks held by a hitstop: how many hitstops hold each one, and its speed
-- before the first. Handles keep the same two values in _holds and _heldScale,
-- shared with the emit module's handle:freeze().
local heldTracks: { [AnimationTrack]: { holds: number, speed: number } } = {}

-- Freezes AnimationTracks and VFX handles in lockstep for `seconds`, then resumes
-- each one at its previous speed. Hitstops may overlap: everything resumes when
-- the last one ends. Safe if any track stops or handle finishes mid-hitstop.
function Bind.hitstop(seconds: number, tracks: { AnimationTrack }?, handles: { any }?)
	local frozenTracks: { AnimationTrack } = {}
	if tracks then
		for _, track in tracks do
			if track and track.IsPlaying then
				local held = heldTracks[track]
				if not held then
					held = { holds = 0, speed = track.Speed }
					heldTracks[track] = held
				end
				held.holds += 1
				table.insert(frozenTracks, track)
				track:AdjustSpeed(0)
			end
		end
	end
	local frozenHandles: { any } = {}
	if handles then
		for _, handle in handles do
			if handle and not handle.finished and type(handle.setTimeScale) == "function" then
				if (handle._holds or 0) == 0 then
					handle._heldScale = handle._scale or 1
				end
				handle._holds = (handle._holds or 0) + 1
				table.insert(frozenHandles, handle)
				handle:setTimeScale(0)
			end
		end
	end
	task.delay(math.max(seconds, 0.016), function()
		for _, track in frozenTracks do
			local held = heldTracks[track]
			held.holds -= 1
			if held.holds == 0 then
				heldTracks[track] = nil
				if track.IsPlaying then
					track:AdjustSpeed(held.speed)
				end
			end
		end
		for _, handle in frozenHandles do
			handle._holds -= 1
			if handle._holds == 0 and not handle.finished then
				handle:setTimeScale(handle._heldScale)
			end
		end
	end)
end

-- A clocked handle for effects written in code (moving parts, rebuilt bolts,
-- driven target bodies). It has the same shape as a VFX.play handle, so
-- Bind.hitstop, Capture and Bind.track cleanup treat it like any other effect.
--   update(handle, time, scaledDt) runs every Heartbeat with dt * timeScale.
--   cleanup(handle) runs once on stop.
--   handle._onScale(scale)  optional: push the scale into ParticleEmitter.TimeScale,
--                           Beam.TextureSpeed and similar.
--   handle._onRelease(handle, fade)  optional: start a fade; call handle:stop()
--                           when it ends. Without it, release() stops at once.
-- `duration` nil runs until stop() or release().
local clocks: { any } = {}
local clockConn: RBXScriptConnection? = nil

local function stepClocks(dt: number)
	for i = #clocks, 1, -1 do
		local h = clocks[i]
		if h.finished then
			table.remove(clocks, i)
		else
			local sdt = dt * h._scale
			h.time += sdt
			if h._update then
				local ok, err = pcall(h._update, h, h.time, sdt)
				if not ok then
					warn("[VFX.Bind] clock update: " .. tostring(err))
					h:stop()
				end
			end
			if h.duration and h.time >= h.duration and not h.finished then
				h:stop()
			end
		end
	end
	if #clocks == 0 and clockConn then
		clockConn:Disconnect()
		clockConn = nil
	end
end

function Bind.clock(duration: number?, update: any?, cleanup: any?)
	local h = {
		time = 0,
		finished = false,
		duration = duration,
		_scale = 1,
		_releasing = false,
		-- Bind.track's cleanup releases this handle when the track stops.
		_releaseOnStop = true,
		_update = update,
		_cleanup = cleanup,
	}
	function h:setTimeScale(scale: number)
		if self.finished then
			return
		end
		self._scale = math.max(scale, 0)
		if self._onScale then
			self._onScale(self._scale)
		end
	end
	function h:stop()
		if self.finished then
			return
		end
		self.finished = true
		if self._cleanup then
			local ok, err = pcall(self._cleanup, self)
			if not ok then
				warn("[VFX.Bind] clock cleanup: " .. tostring(err))
			end
		end
	end
	function h:release(fadeSeconds: number?)
		if self.finished or self._releasing then
			return
		end
		self._releasing = true
		if self._onRelease then
			self._onRelease(self, fadeSeconds or 0.25)
		else
			self:stop()
		end
	end
	table.insert(clocks, h)
	if not clockConn then
		clockConn = RunService.Heartbeat:Connect(stepClocks)
	end
	return h
end

-- Creates a dynamic, writhing dual-beam tendril (dark outer silhouette + bright
-- inner core) between two resolved anchors (caster hand/root -> moving target).
-- Returns a tendril handle with :setTimeScale(s), :release(fade?), :stop().
function Bind.tendril(originTarget: Instance, destTarget: Instance, options: { [string]: any }?)
	options = options or {}
	local originInst, originOff = VFX.resolveAnchor(originTarget, options.originAnchor or "Root")
	local destInst, destOff = VFX.resolveAnchor(destTarget, options.destAnchor or "Torso")
	if not originInst or not destInst then
		warn("VFXBind.tendril: could not resolve origin or destination anchor")
		return nil
	end

	local folder = Instance.new("Folder")
	folder.Name = options.name or "_VFXTendril"
	folder.Parent = options.parent or workspace

	local function makeHolder(name: string): (Part, Attachment)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Parent = folder
		local att = Instance.new("Attachment")
		att.Parent = p
		return p, att
	end

	local p0, a0 = makeHolder("Origin")
	local p1, a1 = makeHolder("Dest")

	local width = options.width or 1.4
	local outerColor = options.outerColor or Color3.fromRGB(22, 8, 42)
	local coreColor = options.coreColor or Color3.fromRGB(175, 90, 255)
	local texture = options.texture or ""
	local curveAmp = options.curve or 4.5
	local waveSpeed = options.waveSpeed or 7
	local phase = options.phase or math.random() * math.pi * 2

	local function makeBeam(name: string, col: Color3, w0: number, w1: number, emit: number, bright: number, zOff: number): Beam
		local b = Instance.new("Beam")
		b.Name = name
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(col)
		b.Width0 = w0
		b.Width1 = w1
		b.LightEmission = emit
		b.LightInfluence = 0
		b.Brightness = bright
		b.Segments = options.segments or 24
		b.FaceCamera = true
		b.ZOffset = zOff
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		if texture ~= "" then
			b.Texture = texture
			b.TextureLength = options.textureLength or 3
			b.TextureSpeed = options.textureSpeed or 2.5
			b.TextureMode = Enum.TextureMode.Wrap
		end
		b.Parent = folder
		return b
	end

	local outerBeam = makeBeam("Outer", outerColor, width, width * 0.75, 0, 1, -0.2)
	local coreBeam = makeBeam("Core", coreColor, width * 0.42, width * 0.28, 1, options.brightness or 4, 0.2)

	local handle = {
		root = folder,
		time = 0,
		finished = false,
		_scale = 1,
		_releasing = false,
		_releaseOnStop = true,
		_releaseLeft = 0,
		_releaseDur = 0.25,
	}

	local function worldCf(inst: Instance, off: CFrame): CFrame?
		if not inst.Parent then
			return nil
		end
		if inst:IsA("Attachment") then
			return inst.WorldCFrame * off
		elseif inst:IsA("BasePart") then
			return inst.CFrame * off
		end
		return nil
	end

	local function update(dt: number)
		handle.time += dt * handle._scale
		local cf0 = worldCf(originInst, originOff or CFrame.identity)
		local cf1 = worldCf(destInst, destOff or CFrame.identity)
		if not cf0 or not cf1 then
			handle:stop()
			return
		end
		local pos0 = cf0.Position + (options.originOffset or Vector3.zero)
		local pos1 = cf1.Position + (options.destOffset or Vector3.zero)
		local dir = pos1 - pos0
		local dist = dir.Magnitude
		if dist > 1e-3 then
			local look = CFrame.lookAt(pos0, pos1)
			p0.CFrame = look
			p1.CFrame = CFrame.lookAt(pos1, pos0)
		else
			p0.CFrame = CFrame.new(pos0)
			p1.CFrame = CFrame.new(pos1)
		end

		local arc = math.min(curveAmp, dist * 0.45)
		local wobble0 = math.sin(handle.time * waveSpeed + phase) * arc
		local wobble1 = math.cos(handle.time * (waveSpeed * 0.83) + phase) * arc
		outerBeam.CurveSize0 = wobble0
		outerBeam.CurveSize1 = wobble1
		coreBeam.CurveSize0 = wobble0 * 0.92
		coreBeam.CurveSize1 = wobble1 * 0.92

		if handle._releasing then
			handle._releaseLeft -= dt * math.max(handle._scale, 0.05)
			local alpha = math.clamp(handle._releaseLeft / handle._releaseDur, 0, 1)
			outerBeam.Width0 = width * alpha
			outerBeam.Width1 = width * 0.75 * alpha
			coreBeam.Width0 = width * 0.42 * alpha
			coreBeam.Width1 = width * 0.28 * alpha
			if alpha <= 0 then
				handle:stop()
			end
		end
	end

	local conn = RunService.Heartbeat:Connect(update)
	update(0)

	function handle:setTimeScale(scale: number)
		if not self.finished then
			self._scale = math.clamp(scale, 0, 1)
		end
	end

	function handle:release(fadeSeconds: number?)
		if self.finished or self._releasing then
			return
		end
		self._releasing = true
		self._releaseDur = math.max(fadeSeconds or 0.22, 0.02)
		self._releaseLeft = self._releaseDur
	end

	function handle:stop()
		if self.finished then
			return
		end
		self.finished = true
		conn:Disconnect()
		if folder.Parent then
			folder:Destroy()
		end
	end

	return handle
end

-- Binds an AnimationTrack's markers to VFX callbacks, keeping track of every
-- spawned handle and releasing sustained/tagged effects automatically when the
-- track stops, ends, or the character leaves workspace.
function Bind.track(track: AnimationTrack, character: Model, config: { [string]: any })
	config = config or {}
	local connections: { RBXScriptConnection } = {}
	local activeHandles: { any } = {}
	local taggedHandles: { [string]: { any } } = {}
	local cleaned = false

	local ctx = {
		track = track,
		character = character,
	}

	function ctx:anchor(anchorName: string?)
		return VFX.resolveAnchor(character, anchorName or "Root")
	end

	function ctx:cframe(anchorName: string?, offset: CFrame?): CFrame
		local inst, localOff = VFX.resolveAnchor(character, anchorName or "Root")
		if not inst then
			return (character:GetPivot()) * (offset or CFrame.identity)
		end
		local base = if inst:IsA("Attachment") then inst.WorldCFrame else inst.CFrame
		return base * (localOff or CFrame.identity) * (offset or CFrame.identity)
	end

	function ctx:keep(handle: any, tag: string?)
		if not handle then
			return nil
		end
		table.insert(activeHandles, handle)
		if tag then
			taggedHandles[tag] = taggedHandles[tag] or {}
			table.insert(taggedHandles[tag], handle)
		end
		return handle
	end

	function ctx:play(template: Instance, cframe: CFrame, options: { [string]: any }?, tag: string?)
		local handle = VFX.play(template, cframe, options)
		return self:keep(handle, tag)
	end

	function ctx:attach(template: Instance, anchorName: string?, options: { [string]: any }?, tag: string?)
		local handle = VFX.attach(template, character, anchorName or "Root", options)
		return self:keep(handle, tag)
	end

	function ctx:tendril(destTarget: Instance, options: { [string]: any }?, tag: string?)
		local handle = Bind.tendril(character, destTarget, options)
		return self:keep(handle, tag)
	end

	-- A code-driven effect (Bind.clock) that hitstop, Capture and cancel treat
	-- like any other handle.
	function ctx:clock(duration: number?, update: any?, cleanup: any?, tag: string?)
		return self:keep(Bind.clock(duration, update, cleanup), tag)
	end

	function ctx:release(tag: string?, fadeSeconds: number?)
		local list = if tag then taggedHandles[tag] else activeHandles
		if not list then
			return
		end
		for _, handle in list do
			if handle and not handle.finished then
				if type(handle.release) == "function" then
					handle:release(fadeSeconds)
				elseif type(handle.stop) == "function" then
					handle:stop()
				end
			end
		end
		if tag then
			taggedHandles[tag] = nil
		end
	end

	function ctx:hitstop(seconds: number, extraTracks: { AnimationTrack }?)
		local allTracks = { track }
		if extraTracks then
			for _, t in extraTracks do
				table.insert(allTracks, t)
			end
		end
		Bind.hitstop(seconds, allTracks, activeHandles)
	end

	function ctx:cameraShake(magnitude: number, roughness: number?, fadeSeconds: number?, maxDistance: number?)
		local root = character:FindFirstChild("HumanoidRootPart")
		local origin = if root and root:IsA("BasePart") then root.Position else nil
		Bind.cameraShake(magnitude, roughness, fadeSeconds, origin, maxDistance)
	end

	function ctx:fovPulse(delta: number, inTime: number?, outTime: number?, holdTime: number?)
		Bind.fovPulse(delta, inTime, outTime, holdTime)
	end

	function ctx:impactFrame(style: string?, duration: number?, tintColor: Color3?)
		Bind.impactFrame(style, duration, tintColor)
	end

	local function cleanup(isCancel: boolean)
		if cleaned then
			return
		end
		cleaned = true
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		-- Always release sustained effects, clocks and tendrils so interrupts
		-- never leak visuals. One-shot bursts end on their own, so let them
		-- finish (release() would drop a burst still waiting on its EmitDelay)
		-- unless hardStopOnCancel is set.
		for _, handle in activeHandles do
			if handle and not handle.finished then
				if config.hardStopOnCancel and isCancel then
					if type(handle.stop) == "function" then
						handle:stop()
					end
				elseif handle._sustained or handle._releaseOnStop then
					if type(handle.release) == "function" then
						handle:release()
					elseif type(handle.stop) == "function" then
						handle:stop()
					end
				end
			end
		end
		if type(config.onStop) == "function" then
			config.onStop(ctx, isCancel)
		end
	end

	if type(config.markers) == "table" then
		for markerName, callback in config.markers do
			local conn = track:GetMarkerReachedSignal(markerName):Connect(function(value)
				if not cleaned then
					callback(value, ctx)
				end
			end)
			table.insert(connections, conn)
		end
	end

	table.insert(connections, track.Stopped:Connect(function()
		local nearEnd = track.Length > 0 and track.TimePosition >= track.Length - 0.05
		cleanup(not nearEnd)
	end))
	table.insert(connections, character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			cleanup(true)
		end
	end))

	return {
		ctx = ctx,
		handles = activeHandles,
		cleanup = function()
			cleanup(true)
		end,
	}
end

-- Animator-driven cosmetic binding: automatically calls Bind.track on any
-- client whenever the character's Animator plays a matching animation (by
-- AnimationId or Animation.Name). Good for footsteps, weapon trails, and
-- charge auras without spamming RemoteEvents.
function Bind.onAnimator(animator: Animator, character: Model, map: { [string]: { [string]: any } }): RBXScriptConnection
	return animator.AnimationPlayed:Connect(function(track)
		local anim = track.Animation
		if not anim then
			return
		end
		local cfg = map[anim.AnimationId] or map[anim.Name]
		if cfg then
			Bind.track(track, character, cfg)
		end
	end)
end

return Bind
