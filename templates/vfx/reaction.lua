-- VFX_REACTION 2026-12-10
-- Target reactions for abilities that grab, lift, whip, slam, knock down or
-- fling NPCs, dummies or other players: client-local stand-in bodies, ragdoll
-- (R6 and R15), HRP-driven Bezier moves, ballistic launches with impact
-- callbacks, and the easing/jitter helpers that time them.
--
-- Install as a ModuleScript at ReplicatedStorage.VFX.Reaction (beside Emit and
-- Bind). Everything here is presentation and runs on the client. The server
-- still owns damage, knockback and the real positions; the originals never move.
--
--   local Reaction = require(game.ReplicatedStorage.VFX.Reaction)
--   local bodies, restore = Reaction.proxies(targets)     -- hide originals, clone
--   for _, b in bodies do Reaction.ragdoll(b) end          -- limbs go loose
--   ctx:keep(Reaction.drive(bodies, paths), "move")         -- HRP along a Bezier
--   ctx:keep(Reaction.launch(body, dest, 0.8, { onHit = burstAt }))
--   ... on reset / cancel: restore()
--
-- Every function that runs over time returns a Bind.clock handle, so
-- ctx:hitstop, Capture and Bind.track's cancel cleanup treat it like an emitter.
-- Read references/anim-vfx-sync.md, "Target reactions", before wiring one.

local Bind = require(script.Parent:WaitForChild("Bind"))

local Reaction = {}

-- ------------------------------------------------------------ pure math ----

-- Easing on 0..1. A weighted lift-and-drop reads best as a fast start ("out3")
-- up to a short hang, then a fast drop ("in" / "in3") into the floor.
function Reaction.ease(k: number, mode: string?): number
	k = math.clamp(k, 0, 1)
	if mode == "in" then
		return k * k
	elseif mode == "in3" then
		return k * k * k
	elseif mode == "out" then
		return 1 - (1 - k) * (1 - k)
	elseif mode == "out3" then
		return 1 - (1 - k) ^ 3
	elseif mode == "inout" then
		return if k < 0.5 then 2 * k * k else 1 - (-2 * k + 2) ^ 2 / 2
	end
	return k
end

function Reaction.bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

-- Launch velocity that lands a free body at `dest` after `seconds` under
-- `gravity` studs/s^2 (default workspace.Gravity): v = (d - 0.5*g*T^2) / T.
function Reaction.ballistic(from: Vector3, dest: Vector3, seconds: number, gravity: number?): Vector3
	local g = Vector3.new(0, -(gravity or workspace.Gravity), 0)
	local T = math.max(seconds, 1e-3)
	return (dest - from - g * (0.5 * T * T)) / T
end

-- A seeded Random per target, so delays, durations and spins vary between
-- targets but repeat exactly on every replay (captures stay comparable).
function Reaction.jitter(index: number, seed: number?): Random
	return Random.new(index * 7919 + (seed or 0))
end

-- --------------------------------------------------- client stand-ins ----

local function holder(): Folder
	local found = workspace:FindFirstChild("_VFXReactionBodies")
	if found and found:IsA("Folder") then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = "_VFXReactionBodies"
	made.Archivable = false
	made.Parent = workspace
	return made
end

-- Clones each model into a client-only folder and hides the original for this
-- client. A client cannot simulate parts it does not own, so unanchoring the
-- server's NPC locally does nothing useful: animate the clone instead.
-- Returns the clones (same order) and an idempotent restore() that destroys
-- them and unhides the originals. Call restore() on reset AND on cancel.
function Reaction.proxies(models: { Model }): ({ Model }, () -> ())
	local folder = holder()
	local clones: { Model } = {}
	local undo: { () -> () } = {}
	for _, original in models do
		-- Player characters are Archivable = false, and Clone() then returns nil.
		local wasArchivable = original.Archivable
		original.Archivable = true
		local clone = original:Clone()
		original.Archivable = wasArchivable
		if not clone then
			continue
		end
		for _, d in clone:GetDescendants() do
			if d:IsA("BaseScript") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		local hum = clone:FindFirstChildOfClass("Humanoid")
		if hum then
			-- Keep the Humanoid: R6 shirts and pants only render with one.
			pcall(function()
				hum.EvaluateStateMachine = false
			end)
			hum.PlatformStand = true
			hum.RequiresNeck = false
			hum.BreakJointsOnDeath = false
			hum.AutoRotate = false
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		local root = clone:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
		end
		clone.Parent = folder
		table.insert(clones, clone)

		for _, d in original:GetDescendants() do
			if d:IsA("BasePart") then
				local ltm, cq, cc = d.LocalTransparencyModifier, d.CanQuery, d.CanCollide
				d.LocalTransparencyModifier = 1
				d.CanQuery = false
				d.CanCollide = false
				table.insert(undo, function()
					d.LocalTransparencyModifier, d.CanQuery, d.CanCollide = ltm, cq, cc
				end)
			elseif d:IsA("Decal") or d:IsA("Texture") then
				local tr = d.Transparency
				d.Transparency = 1
				table.insert(undo, function()
					d.Transparency = tr
				end)
			elseif d:IsA("Humanoid") then
				local dd = d.DisplayDistanceType
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				table.insert(undo, function()
					d.DisplayDistanceType = dd
				end)
			end
		end
	end
	local restored = false
	return clones, function()
		if restored then
			return
		end
		restored = true
		for _, f in undo do
			pcall(f)
		end
		for _, c in clones do
			c:Destroy()
		end
	end
end

-- ---------------------------------------------------------------- ragdoll --

-- Starting limits per joint name, degrees: { cone, twist }. "Up" joints
-- (neck, waist) aim the cone up the body, the rest down the limb.
local LIMITS: { [string]: { number } } = {
	Neck = { 40, 30 },
	Waist = { 30, 20 },
	["Left Shoulder"] = { 90, 45 },
	["Right Shoulder"] = { 90, 45 },
	LeftShoulder = { 90, 45 },
	RightShoulder = { 90, 45 },
	LeftElbow = { 75, 10 },
	RightElbow = { 75, 10 },
	LeftWrist = { 30, 10 },
	RightWrist = { 30, 10 },
	["Left Hip"] = { 60, 25 },
	["Right Hip"] = { 60, 25 },
	LeftHip = { 60, 25 },
	RightHip = { 60, 25 },
	LeftKnee = { 75, 10 },
	RightKnee = { 75, 10 },
	LeftAnkle = { 30, 10 },
	RightAnkle = { 30, 10 },
}
local UP_JOINTS = { Neck = true, Waist = true }
Reaction.LIMITS = LIMITS

-- The two parts of a character joint and where it sits on each. R15 avatars
-- join with AnimationConstraints; R6 and older saved rigs with Motor6Ds.
local function jointOf(d: Instance): (BasePart?, BasePart?, Vector3, Vector3)
	if d:IsA("AnimationConstraint") then
		local a0, a1 = d.Attachment0, d.Attachment1
		if a0 and a1 then
			return a0.Parent :: BasePart, a1.Parent :: BasePart, a0.CFrame.Position, a1.CFrame.Position
		end
	elseif d:IsA("Motor6D") then
		return d.Part0, d.Part1, d.C0.Position, d.C1.Position
	end
	return nil, nil, Vector3.zero, Vector3.zero
end

local function partOf(attachment: Attachment?): BasePart?
	return if attachment then attachment:FindFirstAncestorWhichIsA("BasePart") else nil
end

-- Swaps every joint below the root for a limited BallSocketConstraint. The
-- root joint stays, so the HumanoidRootPart still carries the body: anchor it
-- and drive its CFrame (Reaction.drive) and the limbs trail, swing and
-- overshoot by physics. Works on R6 and R15. `limits` overrides LIMITS.
function Reaction.ragdoll(model: Model, limits: { [string]: { number } }?)
	if model:GetAttribute("Ragdoll") then
		return
	end
	model:SetAttribute("Ragdoll", true)
	local parts: { BasePart } = {}
	local parentOf: { [BasePart]: BasePart } = {}
	local descendants = model:GetDescendants()
	for _, motor in descendants do
		local p0, p1, at0, at1 = jointOf(motor)
		if not p0 or not p1 or p0.Name == "HumanoidRootPart" then
			continue -- RootJoint (R6) and Root (R15) stay
		end
		local lim = (limits and limits[motor.Name]) or LIMITS[motor.Name] or { 45, 20 }
		local rot = CFrame.Angles(0, 0, if UP_JOINTS[motor.Name] then math.pi / 2 else -math.pi / 2)
		local a0 = Instance.new("Attachment")
		a0.Name = "RagA0_" .. motor.Name
		a0.CFrame = CFrame.new(at0) * rot
		a0.Parent = p0
		local a1 = Instance.new("Attachment")
		a1.Name = "RagA1_" .. motor.Name
		a1.CFrame = CFrame.new(at1) * rot
		a1.Parent = p1
		local socket = Instance.new("BallSocketConstraint")
		socket.Attachment0 = a0
		socket.Attachment1 = a1
		socket.LimitsEnabled = true
		socket.UpperAngle = lim[1]
		socket.TwistLimitsEnabled = true
		socket.TwistLowerAngle = -lim[2]
		socket.TwistUpperAngle = lim[2]
		socket.MaxFrictionTorque = 5
		socket.Parent = p1
		motor.Enabled = false
		parentOf[p1] = p0
		-- Rig Builder dummies often have every part anchored: free the limbs
		-- (and torso pieces), leave only the HumanoidRootPart anchored.
		p1.Anchored = false
		p1.CanCollide = true
		p1.Massless = false
		if not table.find(parts, p0) then
			if p0.Name ~= "HumanoidRootPart" then
				p0.Anchored = false
			end
			table.insert(parts, p0)
		end
		table.insert(parts, p1)
	end
	-- An AnimationConstraint rig brings its own, much stiffer sockets on the same
	-- joints. Left on, they would override the limits above.
	for _, d in descendants do
		if d:IsA("BallSocketConstraint") then
			local p0, p1 = partOf(d.Attachment0), partOf(d.Attachment1)
			if p0 and p1 and (parentOf[p1] == p0 or parentOf[p0] == p1) then
				d.Enabled = false
			end
		end
	end
	-- A client cannot register PhysicsService collision groups, so stop the
	-- body's own pieces from jittering against each other pair by pair.
	for i = 1, #parts do
		for k = i + 1, #parts do
			local nc = Instance.new("NoCollisionConstraint")
			nc.Part0 = parts[i]
			nc.Part1 = parts[k]
			nc.Parent = parts[i]
		end
	end
end

-- ------------------------------------------------------------ movement ----

local function rootOf(model: Model): BasePart?
	local r = model:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function getCF(model: Model): CFrame
	local r = rootOf(model)
	return if r then r.CFrame else model:GetPivot()
end

local function setCF(model: Model, cf: CFrame)
	local r = rootOf(model)
	if model:GetAttribute("Ragdoll") then
		-- Move only the anchored root. PivotTo would teleport the limbs too and
		-- throw away the lag that makes the body look limp.
		if r and r.Anchored then
			r.CFrame = cf
		end
		return
	end
	model:PivotTo(cf)
end

-- Moves each body along a cubic Bezier from where it is now.
-- paths[i] = {
--   to = CFrame,                 -- end pose (position and facing)
--   dur = seconds, delay = seconds?,
--   ease = "out3" | "in" | "in3" | "inout" | ...,
--   c1 = Vector3?, c2 = Vector3?, -- control offsets from start / end (default +4 Y)
--   spinTurns = number?, spinAxis = Vector3?,
--   onArrive = function(index, body)?  -- landing burst, shake, hitstop
-- }
function Reaction.drive(bodies: { Model }, paths: { { [string]: any } })
	local starts: { CFrame } = {}
	local arrived: { [number]: boolean } = {}
	local total = 0
	for i, body in bodies do
		starts[i] = getCF(body)
		local p = paths[i]
		if p then
			total = math.max(total, (p.delay or 0) + p.dur)
		end
	end
	return Bind.clock(total + 0.02, function(_, t)
		for i, body in bodies do
			local p = paths[i]
			if not p or arrived[i] or not body.Parent then
				continue
			end
			local k = math.clamp((t - (p.delay or 0)) / math.max(p.dur, 1e-3), 0, 1)
			if k <= 0 then
				continue
			end
			local e = Reaction.ease(k, p.ease)
			local s0, s3 = starts[i].Position, p.to.Position
			local up = Vector3.new(0, 4, 0)
			local pos = Reaction.bezier(s0, s0 + (p.c1 or up), s3 + (p.c2 or up), s3, e)
			local rot = starts[i].Rotation:Lerp(p.to.Rotation, e)
			local spin = CFrame.identity
			if p.spinTurns and p.spinTurns ~= 0 then
				spin = CFrame.fromAxisAngle((p.spinAxis or Vector3.xAxis).Unit, p.spinTurns * math.pi * 2 * e)
			end
			setCF(body, CFrame.new(pos) * spin * rot)
			if k >= 1 then
				arrived[i] = true
				if p.onArrive then
					task.spawn(p.onArrive, i, body)
				end
			end
		end
	end)
end

-- Releases a (ragdolled) body onto a ballistic arc that lands at `dest` after
-- `seconds`; the engine does the bounces off walls and floor.
-- opts.spin       AssemblyAngularVelocity (vary it per target with Reaction.jitter)
-- opts.onHit(pos, normal, speed, surface)  on hard contact: once per surface,
--                 plus repeat floor hits above opts.repeatSpeed, at most
--                 opts.maxHits (3) per body, ignoring contacts under opts.minSpeed.
-- Physics does not follow a clock: hitstop or a Capture hold at scale 0 anchors
-- the body and restores its velocities on resume. Slow motion (0 < scale < 1)
-- cannot slow physics, so capture a flight with a hold, not a slow approach.
function Reaction.launch(body: Model, dest: Vector3, seconds: number, opts: { [string]: any }?)
	local o = opts or {}
	local root = rootOf(body)
	if not root then
		return Bind.clock(0.01)
	end
	local v = Reaction.ballistic(root.Position, dest, seconds)
	local parts: { BasePart } = {}
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	root.Anchored = false
	for _, p in parts do
		p.AssemblyLinearVelocity = v
	end
	root.AssemblyAngularVelocity = o.spin or Vector3.zero

	local minSpeed, repeatSpeed, maxHits = o.minSpeed or 14, o.repeatSpeed or 26, o.maxHits or 3
	local speed = v.Magnitude
	local seen: { [Instance]: boolean } = {}
	local hits, lastFloor, clock = 0, -1, 0
	local conns: { RBXScriptConnection } = {}
	local frozen: { { part: BasePart, lin: Vector3, ang: Vector3, anchored: boolean } }? = nil

	local function onTouch(part: BasePart, other: BasePart)
		if frozen or hits >= maxHits or not other.CanCollide or other:IsDescendantOf(body) then
			return
		end
		if other:FindFirstAncestor("_VFXReactionBodies") or speed < minSpeed then
			return
		end
		local cp = other:GetClosestPointOnSurface(part.Position)
		local off = part.Position - cp
		local normal = if off.Magnitude > 0.05 then off.Unit else Vector3.yAxis
		if normal.Y > 0.7 then
			if seen[other] and not (speed > repeatSpeed and clock - lastFloor > 0.35) then
				return
			end
			lastFloor = clock
		elseif seen[other] then
			return
		end
		seen[other] = true
		hits += 1
		if o.onHit then
			task.spawn(o.onHit, cp, normal, speed, other)
		end
	end
	for _, p in parts do
		if p ~= root then
			table.insert(conns, p.Touched:Connect(function(other)
				onTouch(p, other)
			end))
		end
	end

	local handle = Bind.clock(o.duration, function(self, t)
		clock = t
		if not root.Parent then
			self:stop()
			return
		end
		if not frozen then
			speed = root.AssemblyLinearVelocity.Magnitude
		end
	end, function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	handle._onScale = function(scale: number)
		if scale <= 0 and not frozen then
			frozen = {}
			for _, p in parts do
				table.insert(frozen :: any, {
					part = p,
					lin = p.AssemblyLinearVelocity,
					ang = p.AssemblyAngularVelocity,
					anchored = p.Anchored,
				})
			end
			for _, p in parts do
				p.Anchored = true
			end
		elseif scale > 0 and frozen then
			local saved = frozen
			frozen = nil
			for _, s in saved do
				s.part.Anchored = s.anchored
			end
			for _, s in saved do
				if not s.anchored then
					s.part.AssemblyLinearVelocity = s.lin
					s.part.AssemblyAngularVelocity = s.ang
				end
			end
		end
	end
	return handle
end

return Reaction
