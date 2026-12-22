# Engine traps

Each trap below was measured in Roblox Studio (Edit mode, an unsaved test
place, 2026-11-14) unless it says otherwise. The list started from traps
reported by other Roblox skill sets. Only the ones that reproduced here are written as rules. The ones that
did not reproduce are listed at the end, so nobody adds them back without
measuring again.

## VFX

- **`rbxasset://textures/smoke.png` loads nothing.** `ContentProvider:PreloadAsync`
  returns `AssetFetchStatus.Failure` for it. The particle textures under
  `rbxasset://textures/particles/`, such as `smoke_main.dds` and
  `sparkles_main.dds`, load with `Success`. Preload a built-in path once before
  you rely on it.
- **An Attachment under a Model or Folder sits at the world origin.** Its
  `WorldPosition` equals its own `Position` (an Attachment at `5, 5, 5` reports
  `5, 5, 5`), whatever the model's pivot is. Parent every Attachment that an
  emitter, beam or trail uses to a BasePart. Under a part at `10, 0, 0`, the
  same Attachment reports `15, 5, 5`.
- **A script's `Source` must be under 200,000 characters.** Setting it to
  250,000 characters fails with `Unable to assign property Source. Provided
  string length (250000) is greater than or equal to max length (200000)`.
  This limits a generated module, such as a recipe table baked into Luau. Keep
  recipes as JSON for `build.lua`, and split a module before it reaches the
  limit.
- **Read an emitter by naming its properties.** A generic property dump can
  leave out most of a ParticleEmitter. `scripts/inspect-pack.luau recipe` lists
  every property it carries, per class. To copy an effect, use that list or
  `extract`, not a dump. (Reported elsewhere for a Studio MCP property reader. Not
  measured here.)
- **Tint multiplies.** `VFX.play(..., { tint = ... })` in
  `templates/vfx/emit.lua` multiplies each authored colour. It recolours a white
  texture and only darkens a texture that already has colour. This is why the
  skill draws white layers ([vfx-photocraft.md](vfx-photocraft.md)).

The next six were seen while building a multi-target ability in Studio
(2026-12). `templates/vfx/reaction.lua` works around the first four:

- **A client cannot simulate parts it does not own.** Unanchoring a server
  NPC or dummy on the client does not make it fall or fly. Clone it on the
  client, hide the original locally, and animate the clone
  (`Reaction.proxies`, [anim-vfx-sync.md](anim-vfx-sync.md#5-target-reactions-grab-lift-knockback-knockdown-fling)).
- **`Clone()` on a player character returns nil**, because characters are
  `Archivable = false`. Set it true for the clone, then put it back.
- **A client cannot register PhysicsService collision groups.** Stop a body's
  own parts colliding with `NoCollisionConstraint` pairs instead.
- **Physics does not pause for hitstop or a Capture hold.** Those pause
  AnimationTracks and VFX handles only, so a flying body keeps flying while
  everything else is frozen. Anchor it for the hold (`Reaction.launch` does
  this at time scale 0). Trails also keep their last segment during a hold.
- **`GuiObject.Rotation` turns about the centre of the box**, not its anchor
  point. Speed lines built from rotated Frames cross at random points unless
  each has `AnchorPoint = (0.5, 0.5)` and sits at
  `centre + direction * (radius + length / 2)`.
- **Smoke near the floor is cut flat.** Particles intersecting the floor
  render as a hard, dark half-dome. Lift them with an upward `Acceleration`
  (about 1.2 × size), more transparency and a `ZOffset`, and spawn flat
  floor parts at floor + 0.04 studs, never below it.

### Beams and the camera

Seen while building a full-screen effect from Beams (2026-12):

- **`ZOffset` magnifies a Beam.** Unlike a particle, a `FaceCamera` Beam is
  really drawn nearer, so it grows and slides away from the screen centre. At
  45 studs with `ZOffset = 14` it came out about 1.45 times the size, while a
  particle beside it kept its size *(verified side by side)*. To layer Beams
  without that, multiply their widths and their offsets from the view centre
  by `(distance - ZOffset) / distance`, or keep `ZOffset` small.
- **A Beam pushed into the lens ends in a blunt square.** A burst spike ended
  15 studs from the camera with `ZOffset = 14`, which left about 1 stud, and
  its soft tip showed as a wide bar with a cut end (one build; in a
  separate test, Beams without `ZOffset` kept soft tips 4 studs away). Limit
  how far spikes travel toward the camera, counting `ZOffset`.

## Animation

- **Legacy `Cubic` easing runs backwards. `CubicV2` does not.** Sampled at a
  quarter of the way through a 0°–90° pose pair, as a fraction of the turn:

  | Style | In | Out |
  | --- | --- | --- |
  | Linear | 0.25 | 0.25 |
  | Cubic | 0.6 | 0.0 |
  | CubicV2 | 0.0 | 0.6 |

  `CubicV2` `In` starts slow and `Out` starts fast, as the names say. Use
  `CubicV2`. `scripts/animate.mjs` models the reversal for legacy `Cubic` only.
  Do not swap `In` and `Out` for any other style.
- **Pose a rig in Edit mode with the animator, not by hand.** Register the
  KeyframeSequence (`AnimationClipProvider:RegisterAnimationClip`), load it,
  `Play(0)`, `AdjustSpeed(0)`, set `TimePosition`, then call
  `Animator:StepAnimations(0)`. The rig's `Motor6D.Transform` then holds that
  frame. Wait until `track.Length > 0` before you set `TimePosition`.
- **A full-body track at a high priority hides the default walk.** Priority
  wins per joint ([playback.md](playback.md#priorities-and-markers)). An idle at
  `Action` that keys the legs stops the default `Animate` walk from showing on
  those legs. Key only the joints the idle needs, or play it at `Idle`. (From
  the documented priority rules. Not measured here.)

## Studio MCP

- **Send a large module over localhost.** `HttpService:GetAsync` inside
  `execute_luau` can read `http://127.0.0.1:<port>/` in Edit mode. Serve a
  folder with `python -m http.server 8765 --bind 127.0.0.1`, read the file with
  `GetAsync`, and set it as a ModuleScript's `Source`. This avoids pasting a
  10–20 KB module into one call. Bind to `127.0.0.1` only, serve a folder that
  holds only those files, and stop the server when you are done.
  Not every MCP build allows it: the Studio Assistant's built-in MCP refused
  with `HttpService request denied: domain 127.0.0.1:8766 is not in the
  Assistant HTTP allowlist`. When that happens, paste the source instead.
- **`require` caches a ModuleScript.** When you reinstall a module during a
  session, put the new source in a NEW ModuleScript (or a clone) rather than
  editing the required one. Parse-check a large module by cloning it and
  `pcall(require, clone)` before you swap it in.
- **Capturing from `execute_luau` loads a second copy of your modules** in the
  plugin's VM. Two copies of a module that binds render steps by fixed names
  log `UnbindFromRenderStep removed different functions with same reference
  name`. `bind.lua` suffixes its names per load for this reason; do the same in
  any module that calls `BindToRenderStep`.
- **The Edit data model is not reachable while a playtest runs**; stop the
  playtest before editing the place. `execute_luau` also cannot read
  `Lighting.Technology`; ask the user or read it in the Properties pane.
- **Not every console error is yours.** Lines such as `rbxassetid://... Asset
  type does not match` can come from an installed plugin. Check whether the id
  appears in your code before chasing it; a plain playtest without captures is
  the cleanest console check.
- **Check which place an MCP instance has open before you change anything.**
  `game.Name` can read "Place1" in a published game. Use the `name`, `placeId`
  and `persistedToCloud` that `list_roblox_studios` returns, and work only in
  the place the user named for testing.

## Lune

- **Lune 0.10.5's `CFrame.lookAt` gets the Z axis wrong.** Looking from the
  origin toward `(0, 0, -10)` gives a `LookVector` of `(0, 0, 1)`; toward
  `(10, 0, 0)` it is correct. Test camera facing in Studio, not in Lune.

## Reported elsewhere, not reproduced here

- A `print` after a yield in `execute_luau` still reached the console.
- `workspace.CurrentCamera.CFrame`, set in Edit mode, still held the new value
  0.5 s later.

These two can still depend on the MCP build or on whether the Studio window has
focus. When a print or a camera move seems to vanish, check the console or read
the camera back before you assume this list is wrong.
