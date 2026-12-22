-- VFX_EMIT 2026-10-03
-- Plays effects authored as instances with attributes, the convention the
-- popular VFX editors share, so an artist can open and tune what the agent
-- builds. Require it from client code; effects are presentation.
--
--   local VFX = require(game.ReplicatedStorage.VFX.Emit)
--   local handle = VFX.play(game.ReplicatedStorage.VFX.Slam, hitCFrame)
--   local aura = VFX.attach(game.ReplicatedStorage.VFX.Aura, character, "RightHand", { follow = "Full", sustained = true })
--   aura:release()               -- fades out a sustained/attached effect cleanly
--   handle:freeze(0.06)          -- hitstop
--   VFX.emit(sword.Blade)        -- an effect already in place (a weapon, an aura)
--   VFX.play(VFX_FOLDER.Slam, cf, { scale = 0.6, tint = Color3.fromRGB(120, 255, 140) })
--                                -- one template, any size and colour
--   VFX.play(template, cf, { countScale = 0.5 })   -- half the particles on a low-end client
--
-- play options: scale (uniform, about the template's pivot), tint (multiplies
-- every authored colour, so it recolours white textures and only darkens
-- coloured ones), countScale (multiplies EmitCount and Rate; emit() takes it too),
-- sustained (keep enabled emitters/ribbons/lights alive until handle:release()),
-- attachTo / anchor (follow a character part/attachment with rig-agnostic R6/R15 lookup),
-- follow ("Full" | "Position" | "Flat"), offset (CFrame relative to anchor).
--
-- Attributes it reads:
--   ParticleEmitter  EmitDelay, EmitCount (a burst), EmitDuration (emit at Rate for that long)
--   Beam, Trail      EmitDelay, EmitDuration (enabled for that long)
--   PointLight, SpotLight, SurfaceLight
--                    EmitDelay, EmitDuration (on, then Brightness fades to 0 over it)
--   Mesh motion      a Model or Folder holding BaseParts named Start and End.
--                    Start is shown and moves to End's CFrame, Size, Transparency
--                    and Color (and a SpecialMesh's Scale) over Duration seconds;
--                    Decals on Start fade to the Transparency of End's same-named Decal.
--                    Container attributes: EmitDelay, Duration (0.4), Easing ("Quad"),
--                    EasingDirection ("Out"), Spin (degrees about Start's up axis).
--   The effect root  EffectDuration overrides when the effect ends, for an
--                    effect whose emitters run on their own without attributes.
--
-- EmitDelay is absolute, counted from the effect's start; editors that set a
-- delay on a group write it onto every descendant, so delays are not summed.
--
-- One clock drives everything, scaled by the handle's time scale, which also
-- multiplies every emitter's own TimeScale and stretches every trail's Lifetime:
-- setTimeScale(0.1) is slow motion and freeze(seconds) is hitstop for
-- particles, trails and meshes alike.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFX = {}

local MAX_EMIT_COUNT = 500
local MAX_EFFECT_SECONDS = 30
local DEFAULT_MESH_SECONDS = 0.4
local MIN_SCALE, MAX_SCALE = 0.05, 20
local MAX_LIGHT_RANGE = 60

local function numberAttribute(instance, name, default)
	local value = instance:GetAttribute(name)
	if typeof(value) == "number" and value == value then
		return value
	end
	if value ~= nil then
		warn(`VFXEmit: {instance:GetFullName()}.{name} should be a number, got {typeof(value)}`)
	end
	return default
end

local function enumAttribute(instance, name, enumType, default)
	local value = instance:GetAttribute(name)
	if value == nil then
		return default
	end
	local ok, item = pcall(function()
		return (enumType :: any)[value]
	end)
	if ok and item then
		return item
	end
	warn(`VFXEmit: {instance:GetFullName()}.{name} is not a valid {tostring(enumType)} name: {tostring(value)}`)
	return default
end

local function isLight(instance)
	return instance:IsA("PointLight") or instance:IsA("SpotLight") or instance:IsA("SurfaceLight")
end

local Handle = {}
Handle.__index = Handle

-- Schedules `run` at effect time `at`.
function Handle:_at(at, run)
	table.insert(self._events, { at = at, run = run })
	self._ending = math.max(self._ending, at)
end

-- Runs `step(alpha)` every frame from `from` for `seconds` of effect time.
function Handle:_over(from, seconds, step)
	table.insert(self._tracks, { from = from, seconds = math.max(seconds, 1e-3), step = step })
	self._ending = math.max(self._ending, from + seconds)
end

function Handle:_emitter(emitter)
	local delay = numberAttribute(emitter, "EmitDelay", 0)
	local count = numberAttribute(emitter, "EmitCount", nil)
	local duration = numberAttribute(emitter, "EmitDuration", nil)
	if count == nil and duration == nil then
		if self._sustained and emitter.Rate > 0 then
			table.insert(self._emitters, emitter)
			local authored = emitter.TimeScale
			self._timeScales[emitter] = authored
			self._restore[emitter] = { Enabled = emitter.Enabled, TimeScale = authored, Rate = emitter.Rate }
			emitter.Rate *= self._countScale
			emitter.Enabled = false
			self:_at(delay, function()
				if not self._releasing then
					emitter.Enabled = true
				end
			end)
			local lifetime = emitter.Lifetime.Max / math.max(authored, 0.05)
			self._maxLifetime = math.max(self._maxLifetime, lifetime)
		end
		return
	end
	table.insert(self._emitters, emitter)
	-- An emitter's own TimeScale (lingering smoke at 0.7, say) is part of the
	-- design; the handle's time scale multiplies it rather than replacing it.
	local authored = emitter.TimeScale
	self._timeScales[emitter] = authored
	self._restore[emitter] = { Enabled = emitter.Enabled, TimeScale = authored, Rate = emitter.Rate }
	emitter.Enabled = false
	emitter.Rate *= self._countScale
	local lifetime = emitter.Lifetime.Max / math.max(authored, 0.05)
	self._maxLifetime = math.max(self._maxLifetime, lifetime)
	if count ~= nil then
		local scaled = count * self._countScale
		local bounded = math.clamp(math.floor(scaled + 0.5), 0, MAX_EMIT_COUNT)
		if bounded < math.floor(scaled + 0.5) then
			warn(`VFXEmit: {emitter:GetFullName()} EmitCount {count} was bounded to {bounded}`)
		end
		self:_at(delay, function()
			emitter:Emit(bounded)
		end)
		self._ending = math.max(self._ending, delay + lifetime)
	end
	if duration ~= nil then
		self:_at(delay, function()
			if not self._releasing then
				emitter.Enabled = true
			end
		end)
		self:_at(delay + duration, function()
			emitter.Enabled = false
		end)
		self._ending = math.max(self._ending, delay + duration + lifetime)
	end
end

function Handle:_ribbon(ribbon)
	local delay = numberAttribute(ribbon, "EmitDelay", 0)
	local duration = numberAttribute(ribbon, "EmitDuration", nil)
	if duration == nil then
		if self._sustained then
			self._restore[ribbon] = { Enabled = ribbon.Enabled }
			ribbon.Enabled = false
			table.insert(self._ribbons, ribbon)
			self:_at(delay, function()
				if not self._releasing then
					ribbon.Enabled = true
				end
			end)
			if ribbon:IsA("Trail") then
				self._restore[ribbon].Lifetime = ribbon.Lifetime
				table.insert(self._trails, { trail = ribbon, lifetime = ribbon.Lifetime })
				self._maxLifetime = math.max(self._maxLifetime, ribbon.Lifetime)
			end
		end
		return
	end
	self._restore[ribbon] = { Enabled = ribbon.Enabled }
	ribbon.Enabled = false
	table.insert(self._ribbons, ribbon)
	self:_at(delay, function()
		if not self._releasing then
			ribbon.Enabled = true
		end
	end)
	self:_at(delay + duration, function()
		ribbon.Enabled = false
	end)
	if ribbon:IsA("Trail") then
		-- A trail fades in real time; its lifetime follows the time scale instead.
		self._restore[ribbon].Lifetime = ribbon.Lifetime
		table.insert(self._trails, { trail = ribbon, lifetime = ribbon.Lifetime })
		self._ending = math.max(self._ending, delay + duration + ribbon.Lifetime)
		self._maxLifetime = math.max(self._maxLifetime, ribbon.Lifetime)
	end
end

function Handle:_light(light)
	local delay = numberAttribute(light, "EmitDelay", 0)
	local duration = numberAttribute(light, "EmitDuration", nil)
	if duration == nil then
		if self._sustained then
			local brightness = light.Brightness
			self._restore[light] = { Enabled = light.Enabled, Brightness = brightness }
			light.Enabled = false
			table.insert(self._lights, light)
			self:_at(delay, function()
				if not self._releasing then
					light.Enabled = true
				end
			end)
		end
		return
	end
	local brightness = light.Brightness
	self._restore[light] = { Enabled = light.Enabled, Brightness = brightness }
	light.Enabled = false
	table.insert(self._lights, light)
	self:_at(delay, function()
		if not self._releasing then
			light.Enabled = true
		end
	end)
	self:_over(delay, duration, function(alpha)
		light.Brightness = brightness * (1 - TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
	end)
	self:_at(delay + duration, function()
		light.Enabled = false
	end)
end

local function meshScale(part)
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return mesh, mesh and mesh.Scale
end

function Handle:_mesh(container, start, finish)
	local delay = numberAttribute(container, "EmitDelay", 0)
	local duration = numberAttribute(container, "Duration", DEFAULT_MESH_SECONDS)
	local style = enumAttribute(container, "Easing", Enum.EasingStyle, Enum.EasingStyle.Quad)
	local direction = enumAttribute(container, "EasingDirection", Enum.EasingDirection, Enum.EasingDirection.Out)
	local spin = math.rad(numberAttribute(container, "Spin", 0))

	local from = { CFrame = start.CFrame, Size = start.Size, Transparency = start.Transparency, Color = start.Color }
	local to = { CFrame = finish.CFrame, Size = finish.Size, Transparency = finish.Transparency, Color = finish.Color }
	local startMesh, startScale = meshScale(start)
	local _, finishScale = meshScale(finish)
	-- Decals on Start fade to the Transparency of End's decal of the same name.
	-- A Decal is how a mesh shows a texture that fades: TextureID ignores alpha.
	local decals = {}
	for _, child in start:GetChildren() do
		if child:IsA("Decal") then
			local target = finish:FindFirstChild(child.Name)
			local to = target and target:IsA("Decal") and target.Transparency or child.Transparency
			table.insert(decals, { decal = child, from = child.Transparency, to = to })
			self._restore[child] = { Transparency = child.Transparency }
			child.Transparency = 1
		end
	end
	-- End only carries the target values; it is never shown.
	if self._owned then
		finish:Destroy()
	else
		self._restore[finish] = { Transparency = finish.Transparency }
		finish.Transparency = 1
	end
	self._restore[start] = from
	start.Transparency = 1

	self:_over(delay, duration, function(alpha)
		local eased = TweenService:GetValue(alpha, style, direction)
		start.CFrame = from.CFrame:Lerp(to.CFrame, eased) * CFrame.Angles(0, spin * eased, 0)
		start.Size = from.Size:Lerp(to.Size, eased)
		start.Transparency = from.Transparency + (to.Transparency - from.Transparency) * eased
		start.Color = from.Color:Lerp(to.Color, eased)
		if startMesh and startScale and finishScale then
			startMesh.Scale = startScale:Lerp(finishScale, eased)
		end
		for _, entry in decals do
			entry.decal.Transparency = entry.from + (entry.to - entry.from) * eased
		end
	end)
	self:_at(delay + duration, function()
		start.Transparency = 1
		for _, entry in decals do
			entry.decal.Transparency = 1
		end
	end)
end

function Handle:_collect(root)
	local meshes = {}
	local everything = root:GetDescendants()
	table.insert(everything, root)
	for _, instance in everything do
		if instance:IsA("BasePart") and self._owned then
			-- Effect parts never collide, cast shadows or answer raycasts.
			instance.Anchored = true
			instance.CanCollide = false
			instance.CanQuery = false
			instance.CanTouch = false
			instance.CastShadow = false
		end
		if instance:IsA("ParticleEmitter") then
			self:_emitter(instance)
		elseif instance:IsA("Beam") or instance:IsA("Trail") then
			self:_ribbon(instance)
		elseif isLight(instance) then
			self:_light(instance)
		elseif instance:IsA("Model") or instance:IsA("Folder") then
			local start = instance:FindFirstChild("Start")
			local finish = instance:FindFirstChild("End")
			if start and finish and start:IsA("BasePart") and finish:IsA("BasePart") then
				table.insert(meshes, { instance, start, finish })
			end
		end
	end
	-- Meshes last, so End is read before anything else could change it.
	for _, mesh in meshes do
		self:_mesh(mesh[1], mesh[2], mesh[3])
	end
end

function Handle:setTimeScale(scale)
	-- A finished effect has put back what it changed; scaling it again would undo that.
	if self.finished then
		return
	end
	self._scale = math.clamp(scale, 0, 1)
	for _, emitter in self._emitters do
		emitter.TimeScale = self._timeScales[emitter] * self._scale
	end
	for _, entry in self._trails do
		-- Trail.Lifetime stops at 20 s, which is as near to frozen as a trail gets.
		entry.trail.Lifetime = math.min(entry.lifetime / math.max(self._scale, entry.lifetime / 20), 20)
	end
end

-- Hitstop: holds particles and meshes for `seconds` of real time. Freezes may
-- overlap each other and Bind.hitstop, which shares _holds and _heldScale; the
-- effect resumes when the last one ends.
function Handle:freeze(seconds)
	if self._holds == 0 then
		self._heldScale = self._scale
	end
	self._holds += 1
	self:setTimeScale(0)
	task.delay(seconds, function()
		self._holds -= 1
		if self._holds == 0 and not self.finished then
			self:setTimeScale(self._heldScale)
		end
	end)
end

-- Gracefully stops emitting on a sustained or attached effect and lets existing
-- particles and trails fade out before destroying/restoring it.
function Handle:release(fadeSeconds)
	if self.finished or self._releasing then
		return
	end
	self._releasing = true
	self._sustained = false
	for _, emitter in self._emitters do
		emitter.Enabled = false
	end
	for _, ribbon in self._ribbons do
		ribbon.Enabled = false
	end
	for _, light in self._lights do
		light.Enabled = false
	end
	self._events = {}
	local waitTime = if fadeSeconds ~= nil then math.max(fadeSeconds, 0) else self._maxLifetime
	self._ending = self.time + waitTime
	if waitTime <= 0 and #self._tracks == 0 then
		self:stop()
	end
end

function Handle:_updateFollow()
	local follow = self._follow
	if not follow then
		return
	end
	local target = follow.target
	if not target or not target.Parent then
		if self._sustained then
			self:release()
		end
		self._follow = nil
		return
	end
	local cf = follow.getCFrame()
	if not cf then
		return
	end
	if self.root:IsA("Model") then
		self.root:PivotTo(cf)
	elseif self.root:IsA("BasePart") then
		self.root.CFrame = cf
	end
end

function Handle:_step(dt)
	self:_updateFollow()
	self.time += dt * self._scale
	local now = self.time
	local pending = {}
	for _, event in self._events do
		if event.at <= now then
			event.run()
		else
			table.insert(pending, event)
		end
	end
	self._events = pending
	local running = {}
	for _, track in self._tracks do
		if now >= track.from then
			local alpha = math.min((now - track.from) / track.seconds, 1)
			track.step(alpha)
			if alpha < 1 then
				table.insert(running, track)
			end
		else
			table.insert(running, track)
		end
	end
	self._tracks = running
	if not self._sustained and now >= self._ending and #self._events == 0 and #self._tracks == 0 then
		self:stop()
	end
end

-- Ends the effect now. An owned copy is destroyed; an effect played in place
-- gets back the state it had before.
function Handle:stop()
	if self.finished then
		return
	end
	self.finished = true
	if self._connection then
		self._connection:Disconnect()
	end
	if self._owned then
		self.root:Destroy()
	else
		for instance, properties in self._restore do
			local target: any = instance
			for name, value in properties do
				target[name] = value
			end
		end
	end
	if self._onDone then
		task.spawn(self._onDone)
	end
end

local function scaleNumbers(sequence, factor)
	local keypoints = {}
	for _, key in sequence.Keypoints do
		table.insert(keypoints, NumberSequenceKeypoint.new(key.Time, key.Value * factor, key.Envelope * factor))
	end
	return NumberSequence.new(keypoints)
end

local function tintColor(color, tint)
	return Color3.new(color.R * tint.R, color.G * tint.G, color.B * tint.B)
end

local function tintColors(sequence, tint)
	local keypoints = {}
	for _, key in sequence.Keypoints do
		table.insert(keypoints, ColorSequenceKeypoint.new(key.Time, tintColor(key.Value, tint)))
	end
	return ColorSequence.new(keypoints)
end

-- Resizes an owned copy about `pivot` before it is placed. Parts keep their
-- rotation and move away from the pivot; everything measured in studs grows.
-- A SpecialMesh that is not a FileMesh already follows its part's Size.
local function scaleEffect(root, pivot, factor)
	local everything = root:GetDescendants()
	table.insert(everything, root)
	for _, instance in everything do
		if instance:IsA("BasePart") then
			local relative = pivot:ToObjectSpace(instance.CFrame)
			instance.Size *= factor
			instance.CFrame = pivot * (relative - relative.Position + relative.Position * factor)
		elseif instance:IsA("Attachment") then
			instance.Position *= factor
		elseif instance:IsA("SpecialMesh") then
			instance.Offset *= factor
			if instance.MeshType == Enum.MeshType.FileMesh then
				instance.Scale *= factor
			end
		elseif instance:IsA("ParticleEmitter") then
			instance.Size = scaleNumbers(instance.Size, factor)
			instance.Speed = NumberRange.new(instance.Speed.Min * factor, instance.Speed.Max * factor)
			instance.Acceleration *= factor
		elseif instance:IsA("Beam") then
			instance.Width0 *= factor
			instance.Width1 *= factor
			instance.CurveSize0 *= factor
			instance.CurveSize1 *= factor
		elseif instance:IsA("Trail") then
			instance.MinLength *= factor
		elseif isLight(instance) then
			instance.Range = math.min(instance.Range * factor, MAX_LIGHT_RANGE)
		end
	end
end

-- Multiplies every authored colour by `tint`. Textures keep their own colour,
-- so a tint recolours white art and only darkens art that is already coloured.
local function tintEffect(root, tint)
	local everything = root:GetDescendants()
	table.insert(everything, root)
	for _, instance in everything do
		if instance:IsA("ParticleEmitter") or instance:IsA("Beam") or instance:IsA("Trail") then
			instance.Color = tintColors(instance.Color, tint)
		elseif instance:IsA("BasePart") then
			instance.Color = tintColor(instance.Color, tint)
		elseif instance:IsA("Decal") or isLight(instance) then
			instance.Color = tintColor(instance.Color, tint)
		end
	end
end

local function positiveNumber(value, name, default, low, high)
	if value == nil then
		return default
	end
	if typeof(value) ~= "number" or value ~= value or value <= 0 then
		warn(`VFXEmit: option {name} should be a positive number, got {tostring(value)}`)
		return default
	end
	return math.clamp(value, low, high)
end

local function groundDropOf(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then
		return 3
	end
	if humanoid and root and root:IsA("BasePart") and humanoid.HipHeight > 0 then
		return humanoid.HipHeight + root.Size.Y * 0.5
	end
	return 3.19
end

local ANCHOR_SPECS = {
	Root = { parts = { "HumanoidRootPart" }, attachments = { "RootAttachment" } },
	Ground = { parts = { "HumanoidRootPart" }, ground = true },
	Feet = { parts = { "HumanoidRootPart" }, ground = true },
	Torso = { parts = { "UpperTorso", "Torso" }, attachments = { "BodyFrontAttachment" } },
	Chest = { parts = { "UpperTorso", "Torso" }, attachments = { "BodyFrontAttachment" } },
	LowerTorso = { parts = { "LowerTorso", "Torso" } },
	Head = { parts = { "Head" }, attachments = { "FaceCenterAttachment" } },
	RightHand = {
		parts = { "RightHand", "Right Arm" },
		attachments = { "RightGripAttachment" },
		r6Offset = CFrame.new(0, -1, 0),
	},
	LeftHand = {
		parts = { "LeftHand", "Left Arm" },
		attachments = { "LeftGripAttachment" },
		r6Offset = CFrame.new(0, -1, 0),
	},
	RightArm = { parts = { "RightLowerArm", "RightUpperArm", "Right Arm" } },
	LeftArm = { parts = { "LeftLowerArm", "LeftUpperArm", "Left Arm" } },
	RightFoot = { parts = { "RightFoot", "Right Leg" }, r6Offset = CFrame.new(0, -1, 0) },
	LeftFoot = { parts = { "LeftFoot", "Left Leg" }, r6Offset = CFrame.new(0, -1, 0) },
	Weapon = { prop = "BodyAttach" },
	OffHand = { prop = "OffHandAttach" },
	Sheath = { prop = "SheathAttach" },
}

-- Resolves a rig-agnostic anchor name on an R15 or R6 character (or accepts a
-- BasePart / Attachment directly). Returns (targetInstance, localOffsetCFrame)
-- where targetInstance is a BasePart or Attachment, or (nil, nil) if missing.
function VFX.resolveAnchor(target, anchorName)
	if typeof(target) ~= "Instance" then
		return nil, nil
	end
	if target:IsA("Attachment") then
		return target, CFrame.identity
	end
	if target:IsA("BasePart") then
		if typeof(anchorName) == "string" then
			local att = target:FindFirstChild(anchorName)
			if att and att:IsA("Attachment") then
				return att, CFrame.identity
			end
		end
		return target, CFrame.identity
	end
	local name = anchorName or "Root"
	local spec = ANCHOR_SPECS[name]
	if spec then
		if spec.prop then
			local propPart = target:FindFirstChild(spec.prop, true)
			if propPart and propPart:IsA("BasePart") then
				return propPart, CFrame.identity
			end
			return nil, nil
		end
		for _, partName in spec.parts do
			local part = target:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				if spec.ground then
					return part, CFrame.new(0, -groundDropOf(target), 0)
				end
				if spec.attachments then
					for _, attName in spec.attachments do
						local att = part:FindFirstChild(attName)
						if att and att:IsA("Attachment") then
							return att, CFrame.identity
						end
					end
				end
				local isR6Part = partName == "Right Arm" or partName == "Left Arm"
					or partName == "Right Leg" or partName == "Left Leg"
				if isR6Part and spec.r6Offset then
					return part, spec.r6Offset
				end
				return part, CFrame.identity
			end
		end
	end
	-- Direct child part or attachment fallback
	local direct = target:FindFirstChild(name) or target:FindFirstChild(name, true)
	if direct and (direct:IsA("BasePart") or direct:IsA("Attachment")) then
		return direct, CFrame.identity
	end
	return nil, nil
end

local function makeAnchorGetter(target, localOffset, followMode, userOffset)
	local extra = userOffset or CFrame.identity
	local mode = followMode or "Full"
	return function()
		local base: CFrame
		if target:IsA("Attachment") then
			base = target.WorldCFrame * localOffset
		elseif target:IsA("BasePart") then
			base = target.CFrame * localOffset
		else
			return nil
		end
		if mode == "Position" then
			return CFrame.new(base.Position) * extra
		elseif mode == "Flat" or mode == "Ground" then
			local look = base.LookVector * Vector3.new(1, 0, 1)
			local flat = if look.Magnitude > 1e-4
				then CFrame.lookAt(base.Position, base.Position + look.Unit)
				else CFrame.new(base.Position)
			return flat * extra
		end
		return base * extra
	end
end

local function start(root, owned, options)
	options = options or {}
	local self = setmetatable({
		root = root,
		time = 0,
		finished = false,
		_owned = owned,
		_scale = 1,
		_holds = 0,
		_heldScale = 1,
		_events = {},
		_tracks = {},
		_emitters = {},
		_ribbons = {},
		_lights = {},
		_timeScales = {},
		_trails = {},
		_restore = {},
		_ending = 0,
		_maxLifetime = 0,
		_sustained = options.sustained == true,
		_releasing = false,
		_follow = options._follow,
		_onDone = options.onDone,
		_countScale = positiveNumber(options.countScale, "countScale", 1, 0.01, 10),
	}, Handle)
	self:_collect(root)
	local override = numberAttribute(root, "EffectDuration", nil)
	if override ~= nil and not self._sustained then
		self._ending = override
	elseif not self._sustained and #self._events == 0 and #self._tracks == 0 then
		warn(`VFXEmit: nothing under {root:GetFullName()} has EmitCount, EmitDuration or Start/End to play`)
	end
	self._ending = math.min(self._ending, MAX_EFFECT_SECONDS)
	self:setTimeScale(options.timeScale or 1)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self:_step(dt)
	end)
	self:_step(0)
	return self
end

-- Clones `template` (a Model or a BasePart), places it at `cframe`, plays it
-- and destroys the copy when the last particle is gone.
-- options: { parent: Instance?, timeScale: number?, onDone: (() -> ())?,
--            scale: number?, tint: Color3?, countScale: number?,
--            sustained: boolean?, follow: ("Full" | "Position" | "Flat")?,
--            offset: CFrame? }
function VFX.play(template, cframe, options)
	options = options or {}
	local copy = template:Clone()
	if not copy:IsA("Model") and not copy:IsA("BasePart") then
		copy:Destroy()
		error(`VFXEmit.play: {template:GetFullName()} must be a Model or a BasePart`)
	end
	local factor = positiveNumber(options.scale, "scale", 1, MIN_SCALE, MAX_SCALE)
	if factor ~= 1 then
		scaleEffect(copy, if copy:IsA("Model") then copy:GetPivot() else copy.CFrame, factor)
	end
	if options.tint ~= nil then
		if typeof(options.tint) == "Color3" then
			tintEffect(copy, options.tint)
		else
			warn(`VFXEmit: option tint should be a Color3, got {typeof(options.tint)}`)
		end
	end
	if copy:IsA("Model") then
		copy:PivotTo(cframe)
	else
		copy.CFrame = cframe
	end
	copy.Parent = options.parent or workspace
	return start(copy, true, options)
end

-- Clones `template` and attaches it to an R15/R6 character anchor (or any
-- BasePart / Attachment). Parts remain Anchored and follow on Heartbeat so
-- Humanoid physics are never disturbed.
-- anchorName: "Root" | "Ground" | "Torso" | "Head" | "RightHand" | "LeftHand"
--           | "RightFoot" | "LeftFoot" | "Weapon" | "OffHand" | "Sheath" | part/attachment name.
-- options: same as VFX.play plus follow ("Full" | "Position" | "Flat") and offset (CFrame).
function VFX.attach(template, target, anchorName, options)
	options = options or {}
	local resolved, localOffset = VFX.resolveAnchor(target, anchorName)
	if not resolved then
		warn(`VFXEmit.attach: could not resolve anchor "{tostring(anchorName)}" on {tostring(target)}`)
		return nil
	end
	local defaultMode = if anchorName == "Ground" or anchorName == "Feet" then "Flat" else "Full"
	local getter = makeAnchorGetter(resolved, localOffset, options.follow or defaultMode, options.offset)
	local startCf = getter() or CFrame.identity
	local merged = table.clone(options)
	merged._follow = { target = resolved, getCFrame = getter }
	return VFX.play(template, startCf, merged)
end

-- Plays the effects under `root` where they already are, and restores them
-- afterwards. For an effect that lives on a weapon or a character.
-- options: { timeScale: number?, onDone: (() -> ())?, countScale: number?, sustained: boolean? }
function VFX.emit(root, options)
	return start(root, false, options)
end

-- Exposed for headless tests (tests/emit-scale.luau); play() calls them on its copy.
VFX._scaleEffect = scaleEffect
VFX._tintEffect = tintEffect

return VFX
