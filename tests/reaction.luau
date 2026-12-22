-- Headless checks for templates/vfx/bind.lua's clocked handle and render-step
-- names, and templates/vfx/reaction.lua's arc math and ragdoll joints, run with
--   lune run tests/reaction.luau
-- Lune has Roblox datatypes and instances but no running engine, so Heartbeat,
-- task.delay and the camera are stubs. Physics still needs a Studio check.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local Instance = roblox.Instance
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local failures = 0
local function check(ok: boolean, label: string)
	if not ok then
		failures += 1
		print(`FAIL {label}`)
	end
end
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-4)
end

-- ------------------------------------------------------------- stubs ----
local function loadBind(guid: string)
	local heartbeat: { (number) -> () } = {}
	local renderSteps: { string } = {}
	local delayed: { () -> () } = {}
	local RunService = {
		IsClient = function()
			return true
		end,
		Heartbeat = {
			Connect = function(_, fn)
				table.insert(heartbeat, fn)
				return {
					Disconnect = function()
						local i = table.find(heartbeat, fn)
						if i then
							table.remove(heartbeat, i)
						end
					end,
				}
			end,
		},
		BindToRenderStep = function(_, name)
			table.insert(renderSteps, name)
		end,
		UnbindFromRenderStep = function() end,
	}
	local services = {
		RunService = RunService,
		HttpService = {
			GenerateGUID = function()
				return guid
			end,
		},
	}
	local env = {
		game = {
			GetService = function(_, name)
				return services[name] or {}
			end,
		},
		script = { Parent = { WaitForChild = function(_, n)
			return n
		end } },
		require = function()
			return {}
		end,
		workspace = { CurrentCamera = { CFrame = CFrame.new() }, Gravity = 196.2 },
		task = {
			delay = function(_, fn)
				table.insert(delayed, fn)
			end,
			spawn = function(fn, ...)
				fn(...)
			end,
		},
		Enum = roblox.Enum,
		CFrame = CFrame,
		Vector3 = Vector3,
		warn = function() end,
	}
	local Bind = luau.load(fs.readFile("templates/vfx/bind.lua"), { debugName = "bind.lua", environment = env })()
	local function step(dt: number)
		for _, fn in table.clone(heartbeat) do
			fn(dt)
		end
	end
	return Bind, step, renderSteps, delayed, env
end

-- --------------------------------------------- render-step name collisions ----
-- Two loaded copies of Bind (a plugin VM, a stale require) must not share names,
-- or one copy's UnbindFromRenderStep removes the other's camera shake.
local function stepNamesCollide(guidA: string, guidB: string): boolean
	local A, _, namesA = loadBind(guidA)
	local B, _, namesB = loadBind(guidB)
	A.cameraShake(1)
	B.cameraShake(1)
	for _, a in namesA do
		if table.find(namesB, a) then
			return true
		end
	end
	return #namesA == 0
end
check(not stepNamesCollide("aaaaaaaa-1", "bbbbbbbb-2"), "two Bind copies use distinct render-step names")
-- sabotage: identical ids must be caught
check(stepNamesCollide("cccccccc-1", "cccccccc-1"), "sabotage: identical render-step ids are detected")

-- -------------------------------------------------------- Bind.clock ----
do
	local Bind, step, _, delayed = loadBind("dddddddd-1")
	local scales, cleanups = {}, 0
	local h = Bind.clock(nil, function() end, function()
		cleanups += 1
	end)
	h._onScale = function(s)
		table.insert(scales, s)
	end
	check(h._releaseOnStop == true, "clock is marked for release when the track stops")
	step(0.1)
	check(near(h.time, 0.1), "clock advances by dt")
	h:setTimeScale(0.5)
	step(0.1)
	check(near(h.time, 0.15), "clock advances by dt * timeScale")
	check(scales[1] == 0.5, "_onScale receives the new scale")

	Bind.hitstop(0.05, nil, { h })
	step(0.1)
	check(near(h.time, 0.15), "hitstop freezes a clock handle")
	for _, fn in delayed do
		fn()
	end
	check(h._scale == 0.5, "hitstop restores the previous scale")

	h:release()
	check(h.finished and cleanups == 1, "release without _onRelease stops and cleans up once")
	h:stop()
	check(cleanups == 1, "stop after stop does not clean up twice")

	local timed = Bind.clock(0.2)
	step(0.15)
	check(not timed.finished, "timed clock still running before its duration")
	step(0.1)
	check(timed.finished, "timed clock stops at its duration")

	local broken = Bind.clock(nil, function()
		error("boom")
	end)
	step(0.016)
	check(broken.finished, "a clock whose update errors stops instead of erroring every frame")
end

-- ------------------------------------------------ overlapping hitstops ----
-- A second hitstop during the first must not save the frozen speed as the one
-- to restore, or the animation and its effects stay frozen for good.
do
	local Bind, _, _, delayed = loadBind("abababab-1")
	local h = Bind.clock(nil, function() end)
	h:setTimeScale(0.5)
	local track = { IsPlaying = true, Speed = 1.5 }
	function track:AdjustSpeed(speed: number)
		self.Speed = speed
	end
	Bind.hitstop(0.1, { track }, { h })
	Bind.hitstop(0.2, { track }, { h })
	delayed[1]()
	check(track.Speed == 0 and h._scale == 0, "overlapping hitstops stay frozen until the last one ends")
	delayed[2]()
	check(track.Speed == 1.5 and h._scale == 0.5, "overlapping hitstops restore the original speeds")
	Bind.hitstop(0.1, { track }, { h })
	delayed[3]()
	check(track.Speed == 1.5 and h._scale == 0.5, "a later hitstop still restores the original speeds")

	-- The same track listed twice in one call, as ctx:hitstop can do.
	Bind.hitstop(0.1, { track, track }, { h, h })
	delayed[4]()
	check(track.Speed == 1.5 and h._scale == 0.5, "a track or handle listed twice is restored")

	-- A track that stops mid-freeze keeps its speed untouched.
	Bind.hitstop(0.1, { track }, nil)
	track.IsPlaying = false
	delayed[5]()
	track.IsPlaying, track.Speed = true, 2
	Bind.hitstop(0.1, { track }, nil)
	delayed[6]()
	check(track.Speed == 2, "a track stopped mid-hitstop leaves no stale saved speed")
end

-- ------------------------------------------------- Bind.track cleanup ----
-- Uses the real emit.lua handles: when the track stops, a one-shot burst still
-- waiting on its EmitDelay must fire, while looping effects are released.
local function trackCase(timePosition: number, hardStop: boolean?)
	local Bind, step, _, delayed, env = loadBind("ffffffff-1")
	local emitEnv = table.clone(env) :: any
	emitEnv.Instance = Instance
	emitEnv.Color3 = roblox.Color3
	emitEnv.NumberRange = roblox.NumberRange
	emitEnv.NumberSequence = roblox.NumberSequence
	emitEnv.NumberSequenceKeypoint = roblox.NumberSequenceKeypoint
	emitEnv.ColorSequence = roblox.ColorSequence
	emitEnv.ColorSequenceKeypoint = roblox.ColorSequenceKeypoint
	local VFX = luau.load(fs.readFile("templates/vfx/emit.lua"), { debugName = "emit.lua", environment = emitEnv })()

	local world = Instance.new("Folder")
	local function template(attributes: { [string]: number })
		local block = Instance.new("Part")
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 10
		emitter.TimeScale = 1
		emitter.Lifetime = roblox.NumberRange.new(1, 1)
		for name, value in attributes do
			emitter:SetAttribute(name, value)
		end
		emitter.Parent = block
		return block
	end

	local onStopped
	local track = {
		Length = 1,
		TimePosition = timePosition,
		Stopped = { Connect = function(_, fn)
			onStopped = fn
			return { Disconnect = function() end }
		end },
	}
	local character = { AncestryChanged = { Connect = function()
		return { Disconnect = function() end }
	end } }
	local session = Bind.track(track, character, { hardStopOnCancel = hardStop })

	local result = { fired = false }
	local burst = VFX.play(template({ EmitCount = 5, EmitDelay = 0.5 }), CFrame.new(), { parent = world })
	-- Lune cannot run ParticleEmitter:Emit, so record the pending event instead.
	burst._events[1].run = function()
		result.fired = true
	end
	local aura = VFX.play(template({}), CFrame.new(), { parent = world, sustained = true })
	local clock = Bind.clock(nil, function() end)
	for _, handle in { burst, aura, clock } do
		session.ctx:keep(handle, "tag")
	end

	-- handle:freeze and Bind.hitstop overlap on the same handle.
	aura:setTimeScale(0.5)
	aura:freeze(0.1)
	Bind.hitstop(0.2, nil, { aura })
	aura:freeze(0.3)
	delayed[1]()
	delayed[2]()
	result.heldTogether = aura._scale == 0
	delayed[3]()
	result.freezeRestored = aura._scale == 0.5

	step(0.1)
	onStopped()
	result.auraReleased = aura._releasing or aura.finished
	result.clockFinished = clock.finished
	step(0.5)
	return result
end
for label, position in { ["a natural end"] = 1, ["a cancel"] = 0.3 } do
	local r = trackCase(position)
	check(r.fired, `a delayed one-shot burst still fires after {label}`)
	check(r.heldTogether and r.freezeRestored, "overlapping freeze and hitstop restore the original scale")
	check(r.auraReleased, `a sustained effect is released on {label}`)
	check(r.clockFinished, `a clock handle is released on {label}`)
end
check(not trackCase(0.3, true).fired, "hardStopOnCancel drops a delayed burst on a cancel")
check(trackCase(1, true).fired, "hardStopOnCancel leaves a natural end alone")

-- ------------------------------------------------------ Reaction math ----
local Bind = loadBind("eeeeeeee-1")
local reactionEnv = {
	script = { Parent = { WaitForChild = function(_, n)
		return n
	end } },
	require = function()
		return Bind
	end,
	workspace = { Gravity = 196.2 },
	Vector3 = Vector3,
	CFrame = CFrame,
	Enum = roblox.Enum,
	Instance = Instance,
}
local Reaction = luau.load(fs.readFile("templates/vfx/reaction.lua"), { debugName = "reaction.lua", environment = reactionEnv })()

local function landsAt(velocity: Vector3, from: Vector3, dest: Vector3, T: number, g: number): boolean
	local gv = Vector3.new(0, -g, 0)
	local p = from + velocity * T + gv * (0.5 * T * T)
	return (p - dest).Magnitude < 1e-3
end
for _, case in
	{
		{ Vector3.new(0, 5, 0), Vector3.new(30, 0, -10), 0.8 },
		{ Vector3.new(4, 12, 4), Vector3.new(-20, 3, 18), 1.3 },
		{ Vector3.new(0, 3, 0), Vector3.new(0, 3, -40), 0.5 },
	}
do
	local v = Reaction.ballistic(case[1], case[2], case[3])
	check(landsAt(v, case[1], case[2], case[3], 196.2), `ballistic lands on {case[2]} after {case[3]} s`)
end
-- sabotage: gravity with the wrong sign must miss
do
	local from, dest, T = Vector3.new(0, 5, 0), Vector3.new(30, 0, -10), 0.8
	local wrong = (dest - from - Vector3.new(0, 196.2, 0) * (0.5 * T * T)) / T
	check(not landsAt(wrong, from, dest, T, 196.2), "sabotage: a flipped gravity sign is caught")
end

local p0, p1, p2, p3 = Vector3.new(0, 0, 0), Vector3.new(0, 10, 0), Vector3.new(10, 10, 0), Vector3.new(10, 0, 0)
check((Reaction.bezier(p0, p1, p2, p3, 0) - p0).Magnitude < 1e-6, "bezier starts at p0")
check((Reaction.bezier(p0, p1, p2, p3, 1) - p3).Magnitude < 1e-6, "bezier ends at p3")
for _, mode in { "linear", "in", "in3", "out", "out3", "inout" } do
	local prev, mono = -1, true
	for i = 0, 20 do
		local e = Reaction.ease(i / 20, mode)
		if e < prev - 1e-9 then
			mono = false
		end
		prev = e
	end
	check(near(Reaction.ease(0, mode), 0) and near(Reaction.ease(1, mode), 1) and mono, `ease {mode} runs 0 -> 1 without going back`)
end
check(Reaction.ease(0.25, "out3") > 0.5 and Reaction.ease(0.25, "in3") < 0.05, "out3 starts fast, in3 starts slow")

-- ---------------------------------------------------------- ragdoll ----
local function part(model, name)
	local p = Instance.new("Part")
	p.Name = name
	p.Parent = model
	return p
end
local function motor(parent, name, p0, p1)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.Parent = parent
	return m
end

local function countClass(model, class)
	local n = 0
	for _, d in model:GetDescendants() do
		if d.ClassName == class then
			n += 1
		end
	end
	return n
end

do -- R6
	local m = Instance.new("Model")
	local hrp, torso = part(m, "HumanoidRootPart"), part(m, "Torso")
	local head, la, rl = part(m, "Head"), part(m, "Left Arm"), part(m, "Right Leg")
	for _, p in m:GetChildren() do
		p.Anchored = true -- a Rig Builder dummy, everything anchored
	end
	local root = motor(hrp, "RootJoint", hrp, torso)
	motor(torso, "Neck", torso, head)
	motor(torso, "Left Shoulder", torso, la)
	motor(torso, "Right Hip", torso, rl)
	Reaction.ragdoll(m)
	check(countClass(m, "BallSocketConstraint") == 3, "R6: one ball socket per limb joint")
	check(root.Enabled, "R6: RootJoint stays enabled")
	check(not torso:FindFirstChild("Neck").Enabled, "R6: limb motors are disabled")
	check(countClass(m, "NoCollisionConstraint") == 6, "R6: no self-collision between the 4 body pieces")
	check(not torso.Anchored and not la.Anchored and hrp.Anchored, "R6: limbs and torso unanchored, root stays anchored")
	Reaction.ragdoll(m)
	check(countClass(m, "BallSocketConstraint") == 3, "R6: ragdoll twice adds nothing")
end

do -- R15 (subset)
	local m = Instance.new("Model")
	local hrp, lower, upper = part(m, "HumanoidRootPart"), part(m, "LowerTorso"), part(m, "UpperTorso")
	local head, lua, lla = part(m, "Head"), part(m, "LeftUpperArm"), part(m, "LeftLowerArm")
	local root = motor(lower, "Root", hrp, lower)
	motor(upper, "Waist", lower, upper)
	motor(head, "Neck", upper, head)
	motor(lua, "LeftShoulder", upper, lua)
	motor(lla, "LeftElbow", lua, lla)
	Reaction.ragdoll(m)
	check(countClass(m, "BallSocketConstraint") == 4, "R15: one ball socket per joint below the root")
	check(root.Enabled, "R15: Root stays enabled")
	local waistSocket
	for _, d in m:GetDescendants() do
		if d.ClassName == "BallSocketConstraint" and d.Attachment0 and d.Attachment0.Name == "RagA0_Waist" then
			waistSocket = d
		end
	end
	check(waistSocket ~= nil and waistSocket.UpperAngle == Reaction.LIMITS.Waist[1], "R15: Waist uses its own limits")
	check(waistSocket ~= nil and waistSocket.Attachment0.CFrame.XVector.Y > 0.99, "R15: Waist cone points up the body")
end

do -- R15 with AnimationConstraint joints (subset)
	local m = Instance.new("Model")
	local hrp, lower, upper = part(m, "HumanoidRootPart"), part(m, "LowerTorso"), part(m, "UpperTorso")
	local lua = part(m, "LeftUpperArm")
	local function joint(name, p0, p1, offset, withSocket)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.CFrame = CFrame.new(offset)
		a0.Parent = p0
		a1.Parent = p1
		local c = Instance.new("AnimationConstraint")
		c.Name = name
		c.Attachment0 = a0
		c.Attachment1 = a1
		c.Parent = p1
		if withSocket then
			local s = Instance.new("BallSocketConstraint")
			s.Name = name .. "BallSocket"
			s.Attachment0 = a0
			s.Attachment1 = a1
			s.Parent = p1
		end
		return c
	end
	local root = joint("Root", hrp, lower, Vector3.zero, false)
	joint("Waist", lower, upper, Vector3.new(0, 0.2, 0), true)
	local shoulder = joint("LeftShoulder", upper, lua, Vector3.new(-1, 0.5, 0), true)
	Reaction.ragdoll(m)
	check(root.Enabled, "R15 new joints: Root stays enabled")
	check(not shoulder.Enabled, "R15 new joints: limb AnimationConstraints are disabled")
	check(not lua:FindFirstChild("LeftShoulderBallSocket").Enabled, "R15 new joints: the rig's own socket is off")
	local socket
	for _, d in lua:GetChildren() do
		if d.ClassName == "BallSocketConstraint" and d.Name ~= "LeftShoulderBallSocket" then
			socket = d
		end
	end
	check(socket ~= nil and socket.Enabled, "R15 new joints: our socket replaces it")
	check(
		socket ~= nil and (socket.Attachment0.CFrame.Position - Vector3.new(-1, 0.5, 0)).Magnitude < 1e-4,
		"R15 new joints: the socket sits on the shoulder"
	)
end

if failures > 0 then
	print(`reaction: {failures} failure(s)`)
	process.exit(1)
else
	print("reaction: all checks passed")
end
