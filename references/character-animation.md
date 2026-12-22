# Character animation

Use this to author an R15 or R6 animation, to animate an NPC (see [NPCs](#npcs)),
and to animate a creature or other model on its own rig (see
[Creatures and other models](#creatures-and-other-models)). The steps:

- **check**: `node SKILL_DIR/scripts/animate.mjs <file.json> --sheet <file.png>`
  validates the format, runs the motion checks and draws a contact sheet,
  without touching Studio. Add `--locomotion` for a walk or run, and
  `--grounded` for anything else done standing on the ground, such as an
  attack or an idle: it fails when a foot sinks into the floor, which a crouch
  or lunge easily does. For a model's own rig, add `--rig-json` with the
  reading from `scripts/read_rig.lua`.
- **build**: add `--out <file.lua>` and send that Luau with `execute_luau`. It
  makes the KeyframeSequence under `ServerStorage.Animations` and a temporary
  preview id (`tools.md`, "Animations").
- **publish**: right-click the KeyframeSequence > Save to Roblox, or Save to
  File and `node SKILL_DIR/scripts/upload.mjs Animation file.rbxm`.
- **verify**: play it in Studio (`start_stop_play`), `screen_capture` a few
  moments, and read `get_console_output`.

Start from the [recipe](#recipes) closest to the request and change it. Run check before
build.

## Format

```text
{ name, rig: "R15" | "R6", loop?, priority?, easing?, keyframes: [{ time, name?, easing?, joints: { <Joint>: pose }, markers? }] }
```

`rig` may also be a rigged model's path. `waves` (a chain that sways) and
`gait` (legs that walk), with `duration`, can replace or join `keyframes`;
`references/creature-animation.md` has both.

- Joints: `Root`, `Waist`, `Neck`, `LeftShoulder`, `LeftElbow`, `LeftWrist`,
  `RightShoulder`, `RightElbow`, `RightWrist`, `LeftHip`, `LeftKnee`,
  `LeftAnkle`, `RightHip`, `RightKnee`, `RightAnkle`, and the props `Weapon`,
  `OffHand` and `Sheath` (see "Props").
- The first keyframe is at 0. A joint keyed in any keyframe must also be keyed
  in the first. A joint left out of a later keyframe just keeps moving toward
  its next key.
- A loop's last keyframe must repeat its first, so the loop joins up.
- A joint that turns more than 90° between two of its keys gets in-between
  keys added for it, along the short way round; `animation.inBetweens` in the
  result counts them. Write a big swing as its key poses, not its arithmetic.
- The short way round must be the way you mean. A turn of 175° or more is
  refused, and a wide arc, such as an overhead slash that ends low on the
  other side, needs a key partway along it (the arm forward at the middle
  of the swing) so it goes over the top rather than through the body.
- Elastic and Bounce turns over 90° are not split: split them yourself.
- `easing` is `{ style, direction }`. Styles are Linear, Constant, Cubic,
  CubicV2, Elastic and Bounce; directions are In, Out and InOut. It can be set
  on a joint, a keyframe or the whole animation, and the nearest one applies.

## Markers

A keyframe's `markers` puts named events at its time, for scripts to time
gameplay to: the frame a sword hit lands, a footstep, a whoosh.

```text
{ time: 0.32, joints: {}, markers: [{ name: "Hit", value: "light" }] }
```

- A script listens with `track:GetMarkerReachedSignal("Hit")`; its handler
  receives `value` (a string, `""` when left out).
- A keyframe that only carries markers may key no joints: `joints: {}`.
- A keyframe's `name` is not a marker. It only fires the older
  `KeyframeReached` event, so use `markers` for anything a script waits on.

## Poses

Each pose takes one of these:

- `aim: [right, up, forward]` (shoulders and hips): the direction the upper arm
  or thigh points, seen from the character. `[0, -1, 0]` hangs it at rest,
  `[1, 0, 0]` holds the right arm straight out to the side, and `[0, -1, 0.4]`
  swings a leg forward. The vector does not need to be unit length.
- `bendToward: [right, up, forward]`, with `aim`: which way the elbow or knee
  folds. Leave it out to fold as at rest: arms forward, legs back. A raised
  waving arm folds up: `bendToward: [0, 1, 0]`.
- `bend: degrees` (elbows and knees): 0 is straight and 90 a right angle.
- `rotation: [x, y, z]` (any joint): degrees about the parent part's axes,
  applied as `CFrame.Angles` does. Use it for the torso, head, wrists and
  ankles. `Waist` at -X leans forward and at +X leans back. `Neck` at +X tips
  the head back. An ankle at +X lifts the toe.
- `position: [x, y, z]` (`Root` only): studs that offset the whole body.
  Negative y lowers the body, as a stride or crouch needs.

Prefer `aim` and `bend` for arms and legs. Working out a combined Euler rotation
by hand is where poses go wrong.

## Reaching a point: aimAt

`aimAt: [right, up, forward]` (shoulders and hips) puts the limb's end on a
point, in studs from the HumanoidRootPart's centre, however the body is posed
at that moment. Use it wherever a limb must meet something: a foot on the
ground, a hand on a hilt or on the sheath.

- On R15 the end is the wrist or the ankle, and the elbow or knee bends to
  reach it: `aimAt` keys the elbow or knee, so leave them out of that
  keyframe. On a leg it also keys the ankle, laying the foot flat, facing the
  way the body does.
- On R6, whose limbs cannot bend, the block points through the point: its end
  lands on it only when the point is exactly a limb's length away, and passes
  beyond it when nearer. Check R6 feet with `--grounded`.
- `bendToward` turns the elbow or knee, as with `aim`.
- A point out of reach is refused, saying how far the limb reaches.
- **Planting.** A limb aimed at the same point in one of its keys and the next
  is planted there: the compiler solves it again every thirtieth of a second
  between them, so a foot stays within a few hundredths of a stud of its point
  while the body lunges, drops or turns over it, and keeps its heading. `animation.inBetweens` counts those keys.
- To step, give the foot a different point, and lift it on a key between: a
  foot moved along the ground drags through it.
- **Two-handed holds.** `LeftShoulder: { grip: 0.45 }` puts the left hand
  on the weapon's handle, 0.45 studs from the right hand toward the pommel
  (hands side by side). Between two keys that both grip, the arm follows the
  handle, solved every sixtieth of a second, so the hands stay together
  through the fastest swing. It keys `LeftElbow`: leave it and `LeftWrist`
  out. The handle must be within the left arm's reach: Roblox shoulders are
  wide for their arms, so bring the right hand toward the centre front,
  ideally with `aimAt` (for example `[-0.2, 0.5, 0.8]` for a two-handed
  guard), and turn the torso toward the weapon for low cuts.
- Heights: the ground is 3.19 studs below the HumanoidRootPart's centre on
  R15 and 3 on R6. An R15 ankle stands 0.26 above the ground, so a planted
  R15 ankle is at `up` -2.93; an R6 leg's end is its sole, at -3.

## Recipes

Load only the file that holds the closest recipe:

| File | Recipes |
| --- | --- |
| [r15-basics.md](animation-recipes/r15-basics.md) | Wave, Idle, Walk, Run, Jump |
| [r15-combat.md](animation-recipes/r15-combat.md) | Lunge, Slash, ShadowWhip (a six-beat cast with VFX markers) |
| [r6.md](animation-recipes/r6.md) | Walk, Wave, ShadowWhip for R6 |

Every recipe passes the motion checks, and `tests/animate-recipes.mjs` holds
each one to that. Pass the flags named in the recipe's heading: `--locomotion`
turns on the ground-contact, foot-sliding and gait-symmetry checks.

## Props

A sword, a second blade, a shield or a sheath is animated through a prop
joint. Each moves one part, and the prop's other parts are welded to it:

| Joint | Moves | From | C0 (the game sets it) |
| --- | --- | --- | --- |
| `Weapon` | `BodyAttach` | right hand (R6: `Right Arm`) | `CFrame.new(RightGripAttachment.Position) * CFrame.Angles(math.rad(-90), 0, 0)` |
| `OffHand` | `OffHandAttach` | left hand (R6: `Left Arm`) | `CFrame.new(LeftGripAttachment.Position) * CFrame.Angles(math.rad(-90), 0, 0)` |
| `Sheath` | `SheathAttach` | `LowerTorso` (R6: `Torso`) | R15 `CFrame.new(-1, 0, 0) * CFrame.Angles(math.rad(100), 0, 0)`; R6 `CFrame.new(-1, -0.8, 0) * CFrame.Angles(math.rad(100), 0, 0)` |

- A prop joint takes `rotation` only: degrees about its body part's own axes,
  pivoting at the prop's part.
- A hand prop points forward out of the fist at rest, square to the forearm
  (the prop part's +Y). `[-90, 0, 0]` runs it straight out along the forearm,
  as in a thrust; `[90, 0, 0]` folds it back along the arm; `Y` rolls it
  about the forearm.
- The sheath's mouth sits at the left hip, and at rest it runs back and a
  little down (the prop part's +Y). `rotation` about `X` tips its tail up or
  down; about `Y`, swings it forward or back round the hip.
- The preview draws stand-ins, a 4-stud blade for a hand prop and a 3.8-stud
  sheath, and only for props the animation keys.
- A prop joint may turn up to 7200°/s before the velocity check fails, so a
  fast flick needs no waiver.

Roblox's own grip weld cannot be animated, so the game has to rig each prop:

- the prop's part (`BodyAttach`, `OffHandAttach` or `SheathAttach`)
  unanchored, `CanCollide` off and `Massless` on, with every other part of
  the prop welded to it (`WeldConstraint`), and the prop modelled along the
  part's up (+Y) axis: a blade from the grip, a sheath from its mouth;
- for held props, a Tool with `RequiresHandle` off and no part named
  `Handle`, so Roblox adds no weld of its own, and this Script in the Tool,
  which swaps in the motors the animation drives on equip:

```luau
local tool = script.Parent
local GRIPS = { BodyAttach = { "RightHand", "Right Arm", "RightGripAttachment" }, OffHandAttach = { "LeftHand", "Left Arm", "LeftGripAttachment" } }
local motors: { Motor6D } = {}

tool.Equipped:Connect(function()
	local character = tool.Parent
	for partName, grip in GRIPS do
		local part = tool:FindFirstChild(partName)
		local hand = character:FindFirstChild(grip[1]) or character:FindFirstChild(grip[2])
		local attachment = hand and hand:FindFirstChild(grip[3])
		if part and attachment then
			local motor = Instance.new("Motor6D")
			motor.Name = partName
			motor.Part0 = hand
			motor.Part1 = part
			-- The attachment's position, turned the same on every rig: R15's grip
			-- attachments are already turned this way, R6's are not.
			motor.C0 = CFrame.new(attachment.Position) * CFrame.Angles(math.rad(-90), 0, 0)
			motor.Parent = hand
			table.insert(motors, motor)
		end
	end
end)

tool.Unequipped:Connect(function()
	for _, motor in motors do
		motor:Destroy()
	end
	table.clear(motors)
end)
```

- for a worn sheath, a Model named `Sheath` holding `SheathAttach`, kept in
  `ServerStorage`, and this Script in `StarterCharacterScripts`, which gives
  every character one on spawn:

```luau
local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")
local isR6 = humanoid.RigType == Enum.HumanoidRigType.R6
local body = character:WaitForChild(if isR6 then "Torso" else "LowerTorso")
local sheath = game:GetService("ServerStorage"):WaitForChild("Sheath"):Clone()
local mouth = sheath:WaitForChild("SheathAttach")
local offset = if isR6 then CFrame.new(-1, -0.8, 0) else CFrame.new(-1, 0, 0)

local motor = Instance.new("Motor6D")
motor.Name = "SheathAttach"
motor.Part0 = body
motor.Part1 = mouth
motor.C0 = offset * CFrame.Angles(math.rad(100), 0, 0)
motor.Parent = body
sheath.Parent = character
```

- Play an attack from the tool's `Activated` on the character's `Animator`,
  and apply damage from the animation's `Hit` marker, not from a timer (see
  [playback.md](playback.md#priorities-and-markers)).
- To verify a prop animation in a playtest, equip the tool (and give the
  character its sheath) first: without the motor, verify reports that the
  character has nothing for the prop joint to move.
- For a draw from the sheath, key `Sheath` and `Weapon` together so the blade
  leaves along the sheath's line, and put the right hand on the hilt at the
  sheath's mouth with `aimAt`; the left hand can hold the sheath the same
  way.

## R6

Many places, combat games especially, give players R6 characters: six blocks
with no elbows, wrists, knees, ankles or waist. An R15 animation does not play
on them, so find which rig the players use before animating:

- Look for a `StarterCharacter` in `StarterPlayer` and at the game settings'
  avatar type, or read the character's `Humanoid.RigType` in a running
  playtest. If a place lets players choose, make one animation for each rig.

Set `rig: "R6"`. Its joints are `Root`, `Neck`, `LeftShoulder`,
`RightShoulder`, `LeftHip`, `RightHip` and `Weapon`, and they take poses in the
same terms as on R15: `aim` points an arm or leg the same way, and a
`rotation` turns about the same body axes. There is no `bend`: an R6 arm or
leg swings as one rigid block. The contact sheet draws the R6 blocks. Foot
sliding is reported as not checked for R6: its limit was set on R15 feet.

### Fast ability poses on R6

Snappy anime-style casts, whips and slams hit the same few checker failures on
R6. Fix them at the pose, not by loosening the check:

- **"turns 176° ... twists about itself" on a shoulder.** An arm swung across
  the body to near half a turn cannot tell which way round it goes. Give the
  shoulder's `aim` a `bendToward` such as `[0, 1, 0.2]` so the twist keeps one
  side, or add a key partway.
- **`groundContact` fails on a wide stance.** An R6 leg turns about its top
  edge, so a sideways spread sinks the outer corner of the foot into the floor.
  Use a front/back split instead of a side spread, add a small constant `Root`
  lift (about `+0.05`) through the stance, do not lean on keys that also yaw
  the root, and keep the forward lean to about `-12°`.
- **`velocity` fails on the snap itself.** An impact snap legitimately passes
  the speed limit. Waive it on purpose (`--waive velocity`) and say so in the
  report; fix every other failure.
- **The hit does not read.** Put an anticipation key about 0.1 s before each
  snap (a small pull the other way) and a marker on the snap key itself, so the
  VFX lands on the frame the pose arrives ([anim-vfx-sync.md](anim-vfx-sync.md)).

## NPCs

An NPC is a Model the game moves, not a player's character. Roblox's `Animate`
script is a LocalScript that runs only under a player, so on an NPC it plays
nothing. Give the model a loader instead: `templates/npc/ModelAnimate.server.lua`,
a server Script that plays the model's idle while it stands and its walk or
run while it moves, reading the Humanoid's `Running` speed. It cross-fades over
0.2 s, and what it plays reaches every client. Every copy of the model carries
its loader, so a spawner that clones the NPC needs nothing else.

1. **Make the body.** In Studio, Avatar > Rig Builder makes a stock R15 or R6
   body. With `execute_luau`:

   ```lua
   local npc = game:GetService("Players"):CreateHumanoidModelFromDescriptionAsync(
   	Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
   npc.Name = "Guard"
   npc:PivotTo(CFrame.new(0, 3, 0))
   npc.Parent = workspace
   ```

   Put it where the game keeps it, for example `game.ServerStorage.Guard` for
   a spawner to clone.
2. **Add the loader.** Create a Script named `ModelAnimate` inside the model
   and set its `Source` to the template's text, as `tools.md` installs the VFX
   modules. With no attributes set it plays Roblox's default idle, walk and
   run for the rig, so the NPC animates as soon as the game moves it.
3. **Give it its own animations.** Adapt the Idle and Walk recipes in
   [r15-basics.md](animation-recipes/r15-basics.md) (the Run recipe for a run). Check a gait with `--locomotion` and keep the
   `groundSpeed` the check returns: how fast its planted feet travel backward,
   in studs a second. It is 2.21 for the Walk recipe and 4.08 for the Run.
   Build and publish each, then wire it by setting attributes on the model:
   `AnimIdle`, `AnimWalk` and `AnimRun` to `"rbxassetid://<id>"`, and
   `AnimWalkSpeed` and `AnimRunSpeed` to each gait's ground speed. The loader
   picks up a change at once.
4. **Match its speed to its walk.** The loader plays a gait at the model's
   speed divided by the gait's ground speed, from half to twice as fast, so
   the feet keep pace. Beyond that range they slide. A Humanoid's WalkSpeed
   defaults to 16, which is far beyond the Walk recipe's range of 1.1 to 4.4.
   Either set the NPC's WalkSpeed within the range (the Run recipe suits 2 to
   8.2), or make a faster gait and check it again for its new ground speed:
   halving every keyframe time doubles the ground speed, and a longer stride
   raises it too. Quickened steps alone soon look frantic, so lengthen the
   stride as well, and look at the contact sheet. With a walk and a run
   both timed, the loader plays the run above the speed halfway between
   their ground speeds, and the walk below it.
5. **Move it** from a server Script with `Humanoid:MoveTo` or a path. Do not
   play the idle or walk from that script, since the loader already plays them.
6. **Play a one-shot**, such as an attack or a wave, from the game's script on
   the model's Animator, at `Action` priority so it plays over the walk:

   ```lua
   local animator = npc.Humanoid:WaitForChild("Animator")
   local animation = Instance.new("Animation")
   animation.AnimationId = "rbxassetid://<published id>"
   local attack = animator:LoadAnimation(animation)
   attack.Priority = Enum.AnimationPriority.Action
   attack:GetMarkerReachedSignal("Hit"):Connect(function() --[[ deal damage ]] end)
   attack:Play()
   ```

7. **Verify it in a playtest** (`start_stop_play`). Let the game's script move
   the NPC, or call `Humanoid:MoveTo` on it, and `screen_capture` it walking
   and standing. The walk should play while it moves, the idle while it
   stands, and the feet should not slide; if they do, adjust WalkSpeed or the
   ground speed attributes as in step 4. Read `get_console_output` for
   animation load errors: an animation the place's owner does not own will
   not play.

R6 reports no ground speed, since its feet are not checked for sliding, so
leave its speed attributes unset and the loader plays an R6 gait at its own
pace.

## Creatures and other models

A creature or any model that is not a stock body is animated on its own rig:
give the model's path as `rig`. Load `references/creature-animation.md` for
reading a model's rig, rigging loose pieces with `scripts/rig_model.lua`, `waves` for tails,
tentacles, wings and spines, `gait` for walking any number of legs (it works
on R15 and R6 too), and tested creature recipes.

## Posing a joint from code

An effect can hold a pose without an animation asset, such as an arm raised
toward a target for a cast, by setting the joint's `Transform` every frame.
The recipe, for `Motor6D` and `AnimationConstraint` joints, is in
`references/vfx-camera-world.md`, "A cast pose from code".

## Reading the result

- The contact sheet shows five evenly spaced moments, and a column for each
  named keyframe, each marker and the fastest instant, up to eight in all:
  `sheet.shows` names them. Name the keys that matter (`WindUp`, `Hit`) so a
  fast strike is always drawn. The top row is the front
  three-quarter. The bottom row looks straight at the front, where arm and head
  motion reads; for a gait (`--locomotion`) it looks from the side, where
  strides and foot plants read.
- Check the pose against the request, not only the checks. The checks catch
  broken motion, but a pose can pass them and still not be the gesture that was
  asked for.
- Build the same `name` again to revise an animation: the Luau replaces the
  KeyframeSequence of that name, and gets a new preview id.
