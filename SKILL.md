---
name: roblox-vfx-animation
description: Build, tune, or inspect Roblox VFX in Studio, including particles, beams, trails, slashes, impacts, camera effects, and VFX prefab libraries. Author R6, R15, NPC, and creature animations or combine them with marker-driven effects, hitstop, and target reactions. Create Roblox VFX textures, sprite sheets, and layered 4x4 flipbooks without Studio. Use for requests like "bikin vfx", "efek slash", "animasi serang", "skill ultimate R6", "musuh kepental/ragdoll", or "gambar aset VFX di PhotoCraft".
---

# Roblox VFX and animation

Works with a stock Roblox Studio MCP plus a shell. The references record what
experienced Roblox VFX artists do, measured from about 5,000 particle emitters
in published effects.

For a request to study a place's VFX, inspect the named Studio place read-only.
Sample a few relevant prefabs and check their native properties and
playback dependencies before drawing conclusions. Use the inspection and
adaptation steps in [asset-library.md](references/asset-library.md#inspect-and-adapt-a-studio-prefab).

For build and preview work, start with the Studio MCP setup for the emit, build,
and capture modules. This folder is `SKILL_DIR` in the examples.
[Tools and setup](references/tools.md)

## Texture or flipbook only

When the request is only an image asset, such as "draw a sword slash
spritesheet in PhotoCraft as four white layers", skip Studio and read
[vfx-photocraft.md](references/vfx-photocraft.md). PhotoCraft is the
assembler either way: it builds the grid, keeps every layer white, blurs the
glow, and holds the margin. The shapes come from one of two sources:

- **Procedural**, for exact tapers and coherent frames. Start from
  `scripts/photocraft/slash-gen.mjs`, which already draws a 16-frame slash as
  `slash_hot_core`, `slash_body`, `slash_rim`, and `slash_glow`. For another
  shape, copy it and change the centerline, width profile and stage table.
- **AI-generated source art**, for painterly texture or a supplied style.
  Use the Codex CLI helper (`scripts/codex-layer.mjs` with `--role` and
  optional `--ref`), the Antigravity one (`scripts/agy-layer.mjs`, painted
  colour art on magenta), or another image generator the user prefers.
  Generate a white body sprite on transparent PNG for each distinct stage.
  In PhotoCraft, align the stages, derive the glow from the body, and mask
  any separately drawn core or rim to the body's silhouette.

The two can be mixed, for example a generated body with procedural core,
rim, and shards. Choose the source method from the requested look.
Before delivering, run `sheet-verify.mjs` (margin, white only) and read the
`sheet-review.mjs` render. The user's own numbers, such as a 4 px margin or
the opacity per layer, win over the defaults.

## VFX workflow

Follow these steps for every effect: a hit, slash, explosion, spell, aura, or
pickup.

1. **Brief.** Settle what the effect is for, where it plays (a gameplay event
   or an Edit-mode preview), the viewing distance, and the reference images.
   Check the place's lighting. Load [vfx-design.md](references/vfx-design.md)
   and [vfx-craft.md](references/vfx-craft.md).
   **Size:** if the user gave a size ("60 studs", "explosion besar", "as big
   as the tower"), follow it. Otherwise check the rig (R6 or R15), measure
   the character's height, and size the effect from the ladder in
   [Size against the character](references/vfx-design.md#size-against-the-character).
   Report the size you chose and why.
2. **Plan the layers.** Break the effect, or its reference, into roles in the
   order they appear: anticipation, flash or core, body, rim, glow, debris,
   residue. Give each role its timing and budget. Keep silhouettes asymmetric,
   with tapers.
3. **Source each layer**, cheapest first:
   - **A project library**, when the user named one or the place has one. Sample
     and translate the selected layers into the destination player's timing and
     attachment conventions. Otherwise make the layers for this effect.
     [Asset library guide](references/asset-library.md)
   - **Its own sprites or flipbook.** If a PhotoCraft MCP (`mcp__photocraft__*`)
     or `photocraft-cli` is available, use [vfx-photocraft.md](references/vfx-photocraft.md).
     Draw precise shapes from polygon points, or bring transparent source art
     from Codex CLI or another image generator into PhotoCraft for cleanup,
     layer alignment, and sheet assembly. Otherwise draw with Blender and numpy, or generate
     from a mockup ([vfx-textures.md](references/vfx-textures.md)). For a lit
     volume, render a flipbook from a 3D scene
     ([vfx-rendered-flipbooks.md](references/vfx-rendered-flipbooks.md)).
   - **Meshes** such as crescents, rings, swirls, and domes:
     [vfx-mesh-shapes.md](references/vfx-mesh-shapes.md). For a painted surface that
     bends every frame, such as a sea or a long creature, use
     [vfx-live-surface.md](references/vfx-live-surface.md).
4. **Build in Studio.** Install the emit module (`templates/vfx/emit.lua`) and
   build the instances with `templates/vfx/build.lua`. Load the topics the
   effect needs:
   - [vfx-motion.md](references/vfx-motion.md) for projectiles, trails, beams,
     slashes, dashes, orbs, auras, flat puppets, and long creature bodies;
   - [vfx-camera-world.md](references/vfx-camera-world.md) for camera shake,
     FOV, impact frames, lights, craters, and cast poses;
   - [vfx-ground-rocks.md](references/vfx-ground-rocks.md) for debris that
     matches the surface;
   - measured archives: [Hollow Purple](references/hollow-purple/README.md),
     [Explosion](references/explosion-patterns/README.md),
     [Lightning](references/lightning-sequence.md), and the measured team
     orb in [vfx-motion.md](references/vfx-motion.md#orb-skeleton);
   - [engine-traps.md](references/engine-traps.md) for measured engine
     behaviour that breaks effects without an error.

   To reuse one effect at another size or colour, pass `scale`, `tint` or
   `countScale` to `VFX.play` ([tools.md](references/tools.md#reusing-one-effect-at-another-size-or-colour)).
5. **Review.** Hold 4–6 meaningful moments with `templates/vfx/capture.lua`.
   Screenshot them from close up and from the viewing distance, then check
   full-speed timing ([vfx-polish.md](references/vfx-polish.md)). When matching
   a reference, compare at most twice, then fix what the comparison shows most
   clearly. For an ability, ultimate or showcase, then record a clip and have a
   second AI that never saw the code score it with `scripts/critic.mjs`, for up
   to three rounds, and keep the best version ([vfx-critic.md](references/vfx-critic.md)).
   Skip the critic when the user says so.
6. **Deliver.** Leave a [Workspace Edit-mode preview](references/tools.md#workspace-preview-in-studio-edit-mode),
   or wire the effect into the project's VFX entry point and test it in the
   mode it runs in. Upload only settled textures, meshes, and animations.
   Every upload is permanent and moderated, so say how many you will upload
   first. Report the preview mode, the checks you completed, how to replay
   the effect, and what is approximated. Roblox has no custom shaders, so
   distortion, heat haze, and refraction can only be approximated.

Rules for every effect:
- A burst `ParticleEmitter` has `Rate = 0` and fires through the emit module
  (`EmitCount`, `EmitDelay`).
- Play previews locally. For shared effects, choose delivery according to what
  a missed cue would do. Keep damage decisions on the server.
  [Replication patterns](references/anim-vfx-sync.md#7-client-server-replication-patterns)

## Choreographed ability (R6/R15 animation + VFX together)

When the request combines character motion with VFX—a sword combo, fire punch,
ground slam, grab-and-throw, knockback, tendril whip, or anime-style ultimate—load
[anim-vfx-sync.md](references/anim-vfx-sync.md) alongside the VFX and animation
guides and run one unified pipeline:

1. **Check the rig (`R6` or `R15`) and write a beat sheet.** Map out the beats
   (`Charge`, `Cast`, `TrailOn`/`TrailOff`, `WhipRight`/`WhipLeft`, `Slam`,
   `Hit`, `Release`, `Footstep`) before building anything.
2. **Author the animation with those markers first.** Compile with
   `scripts/animate.mjs --grounded --sheet ... --out ...`, inspect the contact
   sheet, and read `markerTimeline` from its JSON output. Never hardcode
   `task.wait()` timers next to `track:Play()`.
3. **Build modular VFX templates** and install `Emit`, `Build`, `Bind`, and
   `Capture` under `ReplicatedStorage.VFX`. Use `VFX.attach` with logical
   anchor names (`"Ground"`, `"RightHand"`, `"LeftHand"`, `"Torso"`, `"Weapon"`,
   `"Root"`) so the exact same code works on both R6 and R15.
4. **Bind markers with `templates/vfx/bind.lua`.** Use `Bind.track` for
   marker callbacks, sustained auras/trails (`sustained = true`, auto-released
   on cancel/stun), `Bind.tendril` for dynamic curved beams to targets,
   `ctx:hitstop(...)` to freeze animation and VFX in lockstep, and non-drifting
   `ctx:cameraShake` / `ctx:fovPulse` / `ctx:impactFrame`. Write effects that
   particles cannot draw (moving part ropes, rebuilt bolts, pulsing cracks) as
   `ctx:clock(...)` handles so hitstop and cancel reach them too.
5. **Make the targets react** when the ability grabs, lifts, knocks back,
   knocks down or flings anyone. NPCs and other players are not the client's
   to simulate, so animate client-side stand-ins (`Reaction.proxies`), go
   limp with `Reaction.ragdoll`, steer held bodies by their anchored root
   (`Reaction.drive`) and throw them on a ballistic arc (`Reaction.launch`).
   Damage and real positions stay on the server
   ([anim-vfx-sync.md](references/anim-vfx-sync.md#5-target-reactions-grab-lift-knockback-knockdown-fling)).
6. **Verify animation and VFX together.** Pass
   `{ tracks = { track }, handles = session.handles }` to `Capture.start` (or
   step a playtest showcase) and screenshot every key beat so pose, anchors,
   target reactions, and VFX are checked on the same frames.

## Animation workflow

1. Check which rig the place's players use (R15 or R6). Load
   [character-animation.md](references/character-animation.md). For a creature
   or any non-stock model, also load
   [creature-animation.md](references/creature-animation.md). Join loose parts
   into a rig with `scripts/rig_model.lua`, read the rig with
   `scripts/read_rig.lua`, and pass `--rig-json`.
2. Write the pose JSON from the closest recipe, loading only that file from
   the guide's [recipe table](references/character-animation.md#recipes). Run
   `scripts/animate.mjs` with `--sheet`, look at the sheet, and fix it until
   every check passes.
3. Send the Luau it writes with `execute_luau`, and preview the animation on a
   dummy.
4. Load tracks through an `Animator` on a `Humanoid` or `AnimationController`,
   and set `AnimationTrack.Priority` deliberately. Use `GetMarkerReachedSignal()` for cosmetic beats
   such as a swing trail or impact flash. Author the cue in the keyframe's
   `markers` list. The server determines whether the hit lands.
   [Playback details](references/playback.md). Use `CubicV2` easing, not legacy `Cubic`
   ([engine-traps.md](references/engine-traps.md#animation)).
5. An NPC needs its own loader: put `templates/npc/ModelAnimate.server.lua` in
   the model and wire its animations through attributes
   ([character-animation.md](references/character-animation.md#npcs)).

## Files

| Path | Purpose |
| --- | --- |
| `templates/vfx/`, `templates/npc/` | Effect playback, marker binding, capture, and NPC animation. |
| `scripts/` | Rig inspection, pose compilation, texture creation, pack extraction, the VFX critic, and uploads. |
| `tests/` | Headless animation, emission, reaction, sheet, and critic checks. [Test commands](README.md#contributing) |
