# Character animation and VFX choreography (R6 and R15)

Load this alongside [character-animation.md](character-animation.md),
[vfx-design.md](vfx-design.md), and [vfx-craft.md](vfx-craft.md) whenever an
ability, combo, ultimate, or combat move pairs an R6 or R15 character animation
with synchronized visual effects.

The core rule: **the animation is the timeline; VFX reacts to its markers.** Do
not hardcode `task.wait(0.37)` beside `track:Play()`—any speed change, hitstop,
or interrupt immediately desyncs hardcoded timers. Put named markers on the
animation's keyframes and drive every attached aura, weapon trail, tendril,
burst, hitstop, and camera punch from `templates/vfx/bind.lua`.

## 1. Unified ability workflow

1. **Check the rig first.** Confirm whether characters in the place are `R6` or
   `R15` (`Humanoid.RigType` or `StarterCharacter`). If both are supported,
   author one KeyframeSequence per rig with the **same marker names** so one
   `Bind.track` table drives both rigs without branching.
2. **Write the beat sheet.** Break the ability into 3–6 readable beats before
   touching Studio. Example (shadow-tendril slam ultimate):
   - `Charge` (`0.25 s`) — caster braces and raises arms; ground lightning ring
     and rising energy streaks appear under `Ground` and `RightHand`/`LeftHand`.
   - `Cast` (`0.95 s`) — caster thrusts forward; dark tendrils shoot from caster
     to target torsos and wrap them in shadow rings.
   - `WhipRight` (`1.65 s`) — caster sweeps right; tendrils lift and slam targets
     on the right side with ground shockwave + sparks + camera shake.
   - `WhipLeft` (`2.45 s`) — caster whips left; tendrils drag targets across and
     slam them on the left side with shockwave + hitstop.
   - `Slam` (`3.35 s`) — caster drives both hands down; massive vertical burst,
     ground wave, FOV punch, and 2-frame impact flash.
   - `Release` (`4.15 s`) — caster flings arms outward; targets launch along
     curved arcs with trailing energy ribbons, tendrils dissolve, aura fades.
3. **Author and check the animation first.** Build the pose JSON with those
   exact markers and run `node SKILL_DIR/scripts/animate.mjs <file.json> --grounded --sheet <png> --out <lua>`.
   Inspect the contact sheet and read `markerTimeline` from its JSON output to
   verify every beat's exact timestamp. Give every beat a marker, including
   target beats (`Lift`, `SlamHit`, `Land`, `Reset`), and put an anticipation
   key about 0.1 s before each snap so the hit reads. Everything else (VFX,
   target moves, hitstop, camera) runs from those markers, never from a
   `task.wait` beside `track:Play()`. R6 compiler fixes for fast anime poses
   are in [character-animation.md](character-animation.md#fast-ability-poses-on-r6).
4. **Build modular VFX templates.** Put reusable templates under
   `ReplicatedStorage.VFX` (e.g. `ChargeAura`, `HandGlow`, `GroundSlam`,
   `FinisherBurst`, `LaunchRibbon`). Keep body-attached layers white/tintable
   and separate sustained auras (`Rate > 0`, played with `sustained = true`)
   from one-shot bursts (`Rate = 0`, `EmitCount` / `EmitDelay`).
5. **Install `Emit`, `Build`, `Bind`, `Capture`** in `ReplicatedStorage.VFX` and
   wire the animation to the templates with `Bind.track`. Add `Reaction` when
   the ability moves its targets (section 5).
6. **Verify synced beats together.** Pass `{ tracks = { track }, handles = session.handles }`
   to `Capture.start` and step through each marker time (`Charge`, `Cast`,
   `WhipRight`, `Slam`, `Release`, and past the end) so every screenshot shows
   the **character's pose + attached VFX + world bursts** aligned on the same
   frame. Include the target beats (grab, each hit, peak, landing). When
   matching a reference video, compare against a contact sheet of it (a grid
   at about 6 fps) and stop after two fix rounds. Frame the showcase camera on
   purpose and hide distractions such as a `SpawnLocation` locally
   (`LocalTransparencyModifier` and its decal). A plain playtest run without
   captures is the console check.

## 2. Standard marker vocabulary

Using consistent marker names keeps scripts, animations, and VFX reusable across
R6 and R15:

| Marker | Typical `value` | What the VFX layer does |
| --- | --- | --- |
| `Charge` / `WindUp` | `"ground"`, `"hands"`, `"weapon"` | Start sustained charge aura/glow via `ctx:attach(..., { sustained = true }, "charge")`; widen FOV slightly. |
| `Cast` / `Ensnare` | `"targets"`, `"beam"` | Launch projectiles or connect dynamic tendrils (`ctx:tendril(...)`) to targets. |
| `TrailOn` / `SwingStart` | `"Weapon"`, `"RightHand"` | Enable weapon or limb trails (`sustained = true`, tag `"trail"`). |
| `TrailOff` / `SwingEnd` | `"Weapon"`, `"RightHand"` | Call `ctx:release("trail")` so trails stop cleanly after the swing arc. |
| `WhipRight` / `WhipLeft` | `""` or intensity | Directional sweep VFX, target slam arc, ground shockwave + camera shake. |
| `Hit` / `Slam` | `"light"`, `"heavy"`, `"finisher"` | One-shot burst + mesh shockwave + `ctx:hitstop(...)` + `ctx:cameraShake(...)` + `ctx:impactFrame(...)`. |
| `Release` / `Throw` | `""` | Final launch burst, detach/fade `"charge"` and `"tendril"` tags via `ctx:release(...)`. |
| `Footstep` / `Land` | `"LeftFoot"`, `"RightFoot"` | Small dust puff at the foot's ground position. |

## 3. Rig-agnostic R6 and R15 anchors (`VFX.attach`)

`templates/vfx/emit.lua` includes `VFX.resolveAnchor(character, anchorName)` and
`VFX.attach(template, character, anchorName, options)`. Always use logical
anchor names instead of hardcoding `"RightHand"` or `"UpperTorso"`, so one VFX
script works on both R6 and R15:

| Anchor name | R15 resolution | R6 resolution | Default follow mode |
| --- | --- | --- | --- |
| `"Root"` | `HumanoidRootPart.RootAttachment` (or part) | `HumanoidRootPart.RootAttachment` (or part) | `"Full"` |
| `"Ground"` / `"Feet"` | `HumanoidRootPart` shifted down by `HipHeight + Size.Y/2` | `HumanoidRootPart` shifted down by `3` studs | `"Flat"` |
| `"Torso"` / `"Chest"` | `UpperTorso.BodyFrontAttachment` (or part) | `Torso.BodyFrontAttachment` (or part) | `"Full"` |
| `"LowerTorso"` | `LowerTorso` | `Torso` | `"Full"` |
| `"Head"` | `Head.FaceCenterAttachment` (or part) | `Head.FaceCenterAttachment` (or part) | `"Full"` |
| `"RightHand"` | `RightHand.RightGripAttachment` (or part) | `Right Arm.RightGripAttachment` (or `(0, -1, 0)` tip) | `"Full"` |
| `"LeftHand"` | `LeftHand.LeftGripAttachment` (or part) | `Left Arm.LeftGripAttachment` (or `(0, -1, 0)` tip) | `"Full"` |
| `"RightArm"` / `"LeftArm"` | `RightLowerArm` / `LeftLowerArm` | `Right Arm` / `Left Arm` | `"Full"` |
| `"RightFoot"` / `"LeftFoot"` | `RightFoot` / `LeftFoot` | `Right Leg` / `Left Leg` at `(0, -1, 0)` | `"Full"` |
| `"Weapon"` / `"OffHand"` / `"Sheath"` | `BodyAttach` / `OffHandAttach` / `SheathAttach` | Same | `"Full"` |

Follow modes (`options.follow`):
- `"Full"` — matches anchor position and rotation every `Heartbeat` (hand fire,
  blade aura, cast orb). Parts stay `Anchored = true` so Humanoid physics are
  never disturbed.
- `"Position"` — follows position only, staying world-upright (overhead halos,
  floating sigils).
- `"Flat"` — follows horizontal position and yaw only, staying level on the
  floor even when the torso leans forward during a lunge or slam (ground
  lightning rings, cast circles).

**R6 vs R15 pairing notes:**
- R6 limbs do not bend at elbows/knees, so hand positions sweep wider arcs from
  the shoulder; attach slash bursts to `"Root"` with a forward offset (e.g.
  `ctx:cframe("Root", CFrame.new(0, 0.2, -4))`) when you want a consistent combat
  arc across both rigs, and attach glows/trails to `"RightHand"`/`"Weapon"`.
- For sustained auras, pass `{ sustained = true }` and call `ctx:release("tag")`
  when the beat ends. `release()` turns off emission first and lets existing
  particles/trails finish their lifetime before destroying the copy.

## 4. Wiring with `Bind.track`

```luau
local VFX = require(game.ReplicatedStorage.VFX.Emit)
local Bind = require(game.ReplicatedStorage.VFX.Bind)
local Templates = game.ReplicatedStorage.VFX

local session = Bind.track(track, character, {
	markers = {
		Charge = function(_, ctx)
			ctx:attach(Templates.GroundAura, "Ground", { sustained = true }, "charge")
			ctx:attach(Templates.HandGlow, "RightHand", { sustained = true }, "charge")
			ctx:fovPulse(10, 0.4, 0.35, 0.3)
		end,
		TrailOn = function(_, ctx)
			ctx:attach(Templates.SwingTrail, "RightHand", { sustained = true }, "trail")
		end,
		Hit = function(value, ctx)
			local burstCf = ctx:cframe("Root", CFrame.new(0, 0, -4.5))
			ctx:play(Templates.SlashBurst, burstCf)
			ctx:cameraShake(if value == "heavy" then 2.8 else 0.7, 10, 0.45)
			if value == "heavy" then
				ctx:impactFrame("white", 0.045)
				ctx:hitstop(0.065)
			end
		end,
		TrailOff = function(_, ctx)
			ctx:release("trail")
		end,
		Release = function(_, ctx)
			ctx:release("charge")
		end,
	},
})
track:Play(0.08)
```

**Interrupt & cancel safety:** if the caster is stunned or dies mid-swing and
`track:Stop()` fires early, `Bind.track` automatically disconnects every marker
listener and calls `release()` on all sustained handles (`charge`, `trail`,
`tendril`) so nothing stays stuck on the character. Pass `hardStopOnCancel = true`
if even one-shot bursts must vanish immediately on cancel.

## 5. Target reactions (grab, lift, knockback, knockdown, fling)

Any ability that moves the people it hits (a telekinetic lift, a tendril or
chain grab, an uppercut juggle, a shockwave knockdown, a ground-slam scatter)
needs the targets to react on the same beats as the caster.
`templates/vfx/reaction.lua` (`ReplicatedStorage.VFX.Reaction`) holds the
pieces below. `tests/reaction.luau` checks its math and joints headlessly.

**Ownership decides the approach.** The presentation runs on the client, but
NPCs, dummies and other players are not the client's parts. A client cannot
physically simulate a part it does not own, so unanchoring a server NPC locally
does nothing useful.

- `Reaction.proxies(targets)` clones each target into a client-only folder,
  hides the original for this client (`LocalTransparencyModifier = 1`, decals,
  `CanCollide`/`CanQuery` off, name display off), and returns the clones plus a
  `restore()`. Animate only the clones. Call `restore()` on reset and in
  `onStop` (cancel), so nothing is left hidden or duplicated.
- The clone keeps its Humanoid (R6 clothing only renders with one) with
  `EvaluateStateMachine = false`, `PlatformStand`, `BreakJointsOnDeath = false`,
  and `RequiresNeck = false`, so it neither stands itself up nor falls apart.
- The real result (damage, stun, the final position) stays on the server.
  Place or teleport the real target there after the presentation, or let the
  server move it on its own timeline.

**Pick one of three motions per phase:**

| Phase | How | Why |
| --- | --- | --- |
| Rigid (stiff stagger, short pushback) | `Reaction.drive` with no ragdoll: the whole model follows the path | Cheapest, fully repeatable |
| Controlled limp (held, lifted, dragged, whipped, slammed) | `Reaction.ragdoll(body)`, then `Reaction.drive`: only the **anchored HumanoidRootPart** follows the Bezier path | Limbs trail, swing and overshoot by physics. Moving the whole model (`PivotTo`) teleports the limbs and loses the lag |
| Free flight (fling, scatter, launch) | `Reaction.launch(body, dest, seconds, { spin, onHit })` | Unanchors the root with the ballistic velocity `v = (dest - pos - 0.5*g*T^2) / T`; the engine does the bounces off walls and floor |

- `Reaction.ragdoll` swaps every joint below the root (`AnimationConstraint` on
  current R15 avatars, `Motor6D` on R6 and older rigs) for a limited
  `BallSocketConstraint` on R6 and R15 (shoulders about 90°, hips 60°, neck 40°;
  override with the `limits` table) and keeps the root joint. It unanchors
  every part but the root, since Rig Builder dummies come fully anchored. The body's own
  pieces get `NoCollisionConstraint`s, because a client cannot register
  `PhysicsService` collision groups.
- `launch`'s `onHit(pos, normal, speed, surface)` fires on hard contact, once
  per surface, at most 3 times per body. Spawn landing dust, wall cracks and a
  small shake there rather than at a guessed time.
- **Weight the timing.** A lift reads as heavy with a fast start, a short hang
  at the top, and a fast drop: `ease = "out3"` up, then `"in"`/`"in3"` down.
  Give each target its own delay, duration and spin from
  `Reaction.jitter(i)` (a seeded `Random`), so a group does not move in unison
  and every replay matches the previous capture.
- Fire the landing beat from the path's `onArrive` (shockwave, debris,
  `ctx:cameraShake`, a short `ctx:hitstop`) so it lands exactly on contact.

**Physics does not follow the effect clock.** `Bind.hitstop` and a Capture
hold pause animations and handles, not the physics engine. `Reaction.launch`
handles this by anchoring the body while its time scale is 0 and restoring
the velocities on resume. Slow motion (`0 < scale < 1`) still runs physics at
full speed, so capture a mid-flight frame with a hold, not a slow approach.
Trails also keep their last segment during a hold and can look like a
connection that is still there. Check that frame before calling it a bug.

### Code-driven effects (`Bind.clock`)

When emitters alone cannot draw the effect (a rope of parts following a curve,
bolts rebuilt every few frames, a ring of cracks that pulses, driven bodies),
write it as a clocked handle:

```luau
local h = ctx:clock(nil, function(self, t, dt)
	-- move parts from t; dt is already scaled by hitstop / Capture
end, function(self)
	folder:Destroy()
end, "rope")
h._onScale = function(s) emitter.TimeScale = s end            -- keep particles in step
h._onRelease = function(self, fade) --[[ fade out, then ]] self:stop() end
```

`Bind.clock` steps every handle from one Heartbeat with `dt * timeScale`, so
`ctx:hitstop`, `Capture` and the track's cancel cleanup treat it like an
emitter. `Bind.track` releases clocks, tendrils and `sustained` effects when the
track stops, and lets one-shot bursts finish. A handle you write yourself needs
`_releaseOnStop = true` to be released too.

Patterns that worked for code-driven pieces:
- **Thick organic ropes (tendrils, chains, vines, tentacles):** about 15
  cylinder segments along a cubic Bezier from the source to the target,
  thick to thin, with a sine wobble. Move all segments with one
  `workspace:BulkMoveTo` per frame and orient each with
  `CFrame.lookAt(mid, nextPoint) * CFrame.Angles(0, math.rad(90), 0)`.
  One `Highlight` per rope model gives a coloured rim (`FillTransparency`
  about 0.78). Smoke or sparks ride the segments, and textured `Beam`s with
  `TextureMode = Wrap` give the surface (a vein beam with the opposite
  `TextureSpeed` adds flow). A coil around the target is built in the target's
  local frame, so it tumbles with the body. For a light, thin tendril,
  `Bind.tendril` (two beams) is enough.
- **Ground cracks or a lightning ring:** flat, thin Neon parts at floor
  + 0.04 studs, never below the floor, with jagged points rebuilt on a flicker
  interval. Use a radial layout for impacts.
- **Bolts:** a jagged segmented Neon core plus a wider glow with a few forks;
  add a tall bolt flipbook particle at mid-height for the bright read.
- **Vortex:** emitters orbiting a centre with a growing radius.
- **Screen layers:** a colour-correction grade, black/white impact frames of
  2–3 frames, an FOV pulse, a camera shake and the hitstop all fire from the
  same marker. Speed lines as ScreenGui Frames need `AnchorPoint = (0.5, 0.5)`
  ([engine-traps.md](engine-traps.md#vfx)).

**Keep showcases replayable:** store every target's start pose, and on reset
destroy the clones and call `restore()`. Fixed seeds keep replays identical.

## 6. Hitstop, camera, and impact frames

- **Never freeze VFX without freezing the character:** call
  `ctx:hitstop(0.06)` (which runs `Bind.hitstop`) so `track:AdjustSpeed(0)` and
  `handle:setTimeScale(0)` pause and resume on the same clock.
- **Stack only for heavy hits and finishers:** light hits get a subtle camera
  shake (`0.3–0.6`) and short burst; heavy slams get FOV punch (`-8` to `-14`),
  2–3 frames of `impactFrame("black" | "white")`, shake (`2.0–4.0`), and
  `0.05–0.08 s` hitstop.
- **Never drift the camera:** `Bind.cameraShake` uses the `BindToRenderStep`
  undo-before / apply-after pattern from [vfx-camera-world.md](vfx-camera-world.md)
  so the player's camera never tips permanently upward or downward.

## 7. Client-server replication patterns

Effects are presentation; gameplay (damage, stun, knockback, cooldowns) stays on
the server. Choose the replication path that fits the cue:

1. **Remote-driven abilities (combat skills, projectiles, AoE slams):**
   - The server validates the action and determines targets. Use an
     `UnreliableRemoteEvent` for a disposable impact spark. Use an ordered
     `RemoteEvent` when clients depend on receiving start and stop cues.
     For an aura that players can join midway through, replicate its active
     state so each client can render it on arrival and react when it ends.
     [Roblox remote events](https://create.roblox.com/docs/scripting/events/remote)
   - Every client plays the character animation (or binds to the caster's
     already-playing track) via `Bind.track`, spawning local VFX, tendrils, and
     distance-gated camera shake.
2. **Animator-driven cosmetic cues (footsteps, weapon trails, idle auras):**
   - For a replicated player-character track, bind marker callbacks on each
     observing client. Use a server-created `Animator`; for NPCs, start the
     replicated track on the server.
   - On each client, call `Bind.onAnimator(animator, character, animationsMap)`
     once when a character spawns. Whenever that character plays a registered
     animation, every client automatically binds its trails/footsteps/charge
     auras with zero RemoteEvent traffic.
