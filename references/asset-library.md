# Use a project VFX library

Use this to inspect a Studio VFX library or reuse selected layers from a gallery of prefabs.

Inspect a project-specific library first when the user names one. The bundled [VFX Pack](../assets/VfxPack.rbxm) is a source gallery when the project lacks a suitable layer.

## Inspect and adapt a Studio prefab

1. Find the named place in Studio and inspect its Edit data model. Locate the
   library roots with `search_game_tree` and sample relevant effect families.
   Read the child groups, attachment links, native properties, and attribute
   values with their types. Use `inspect_instance` for individual samples or a
   read-only `execute_luau` query for summaries. Use actual instance references
   when siblings share a name. Give those layers distinct names or recipe IDs
   in the destination.
2. Divide a large prefab into callable phases such as charge, release, travel,
   and impact. Treat sibling variants as candidates and use the effect's
   controller or a recording to confirm which layers play together. Check which
   layers belong on the caster, along the path, at contact, or in screen space.
   Keep shared beam or trail endpoints with their carrier. After copying, check
   that both links resolve in the destination to the copied attachments or to
   an intentional target. Judge the layer budget by what overlaps in a beat.
3. Match the destination player's playback contract. A disabled emitter can have
   a positive native `Rate` and an `EmitCount` for a one-shot. For a burst-only
   layer using this skill's player, set `Rate = 0`, keep the numeric `EmitCount`,
   and omit `EmitDuration`. For a timed stream, author a positive `Rate` and
   numeric `EmitDuration`. Keep a count on a stream only when it also needs an
   opening burst. Rebase delays to the chosen phase when it gets its own cue.
   [Supported attributes and timing](vfx-craft.md#1-where-effects-live-and-how-they-play)
4. Read native properties and editor attributes independently. For a mesh pulse,
   set the visible states on the actual `Start` and `End` parts and put numeric
   timing on their Model or Folder. If an animated width or editor curve is
   essential, recreate it explicitly with the destination player's clock.
   [Clocked effects](anim-vfx-sync.md#code-driven-effects-bindclock)

**Place1 samples from Edit mode**

- A slash prefab pairs five disabled particle bursts with three curved beams on
  the same attachment pair. The beam width properties are about 13.6 studs at
  both ends, while `Width0` and `Width1` attributes are zero. Use the native
  widths to read the stored silhouette, then author any width collapse in the
  player that will run it.
- A large cannon prefab stores charge variants, a shot, a beam, and an explosion
  in separate groups. One cone stores two fully transparent parts and a string
  `Duration` of `"0.2"` on their Model alongside editor transparency settings.
  With this skill's player, that pair would stay invisible. Convert the intended
  timing and visible states before previewing the cone.

These observations come from instance properties in Edit mode. Use playback in
the destination to verify when the layers overlap, how they read at the gameplay
camera, and whether the effect cleans up after its final beat.

## Find and extract a layer

Import the pack into a test place using **Explorer → Insert → Import Roblox Model** and inspect the relevant parts in Studio. Alternatively, use [Lune](https://lune-org.github.io/docs/) to search and extract from the model file without opening it in Studio. Run these commands from the skill folder. With [Aftman](https://github.com/LPGhatguy/aftman), run `aftman install` there first; `aftman.toml` pins the Lune version the script was tested with.

~~~sh
lune run scripts/inspect-pack.luau search assets/VfxPack.rbxm "ice spike"
lune run scripts/inspect-pack.luau search assets/VfxPack.rbxm "gigchain beam"
lune run scripts/inspect-pack.luau search assets/VfxPack.rbxm "basichit particle"
~~~

The search shows each object's class, size for parts, and the image URI where present. For the long pointed ice example, inspect **VFXPack → ice spike\ → Model → Meshes/iceSpikesSav_Cone.002**. Its bounds are about **1.50 × 8.66 × 2.09 studs**. Preview it from more than one angle and align its long axis with the direction of the effect. Choose a broader piece if the reference calls for an ice wall.

Pass the selector returned by search to extract a single model. The example selector below matches the slim ice spike in the bundled file. Search again if the file changes.

~~~sh
lune run scripts/inspect-pack.luau extract assets/VfxPack.rbxm 1/122/20/10 IceSpike.rbxm
~~~

When a selected Beam or Trail has sibling endpoints, extraction picks a parent containing both attachments and checks the links after serialization. A standalone emitter can be placed under an Attachment or BasePart in the destination.

## Export a layer as a recipe

`recipe` writes the same selection as JSON steps for `templates/vfx/build.lua`, so you can read, diff and tune every emitter value as text and rebuild it in any place:

~~~sh
lune run scripts/inspect-pack.luau recipe assets/VfxPack.rbxm 1/43 HealAoe.json
~~~

- Each class has a fixed property list, named property by property: Part, Attachment, ParticleEmitter, Beam, Trail and the three lights, plus number, string and boolean attributes. Other classes are skipped with their children, and the command lists them.
- The first part goes to the origin. Parts come back anchored and non-colliding.
- A MeshPart comes back as a plain Part that holds its emitters, beams and trails, because a script cannot set `MeshId`. Take the mesh itself with `extract`.
- Beam and Trail links become `link` steps.
- Build it with `Build.run("game.ReplicatedStorage.VFX.HealAoe", json)`, then play it with `VFX.play` and its `scale`, `tint` and `countScale` options ([tools.md](tools.md)).
- Pack emitters usually carry no `EmitCount` or `EmitDuration`, so `VFX.play` has nothing to fire. Before you play the effect, add those attributes in the JSON, and `Rate: 0` on burst layers.

Checked 2026-11-14: HealAoe (5 emitters) and a linked Beam rebuilt in Studio with every texture and both links in place.

## Pack meshes from code

A script cannot set `MeshId`, but it can make the MeshPart:
`AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://<meshId>"))`.
Do it once at load, name each mesh by its role (`FloorWave`, `FlatShock`,
`VortexShock`, `Crescent`, `Ring`, `Dome`), and keep them under a
`ReplicatedStorage.VFX.Meshes` folder to clone per effect.

One "mesh pulse" helper covers most impact meshes: clone, grow from `size0` to
`size1`, spin, and fade `Transparency` over a short duration, stepped by a
`Bind.clock` handle so hitstop freezes it ([anim-vfx-sync.md](anim-vfx-sync.md#code-driven-effects-bindclock)).
Neon reads as glowing light; SmoothPlastic in a dark colour makes the shadow
or smoke version of the same mesh (a dark dome, a black floor wave). Floor
waves, shock rings and domes cover most slams and landings.

## Apply the selected assets

1. Break the image into roles such as silhouette, underlay, core, directional streak, and residue. Select the smallest set of parts, meshes, beams, or emitters that can reproduce those roles. Compare each candidate's shape at the intended gameplay distance.
2. Treat the gallery as a source collection. Inspect it read-only and work in the explicitly named destination place. Import or copy the selected layers there when the user asks you to build the effect. Match their scale, color, orientation, and timing to the reference and the game's visual style.
3. Review embedded scripts and dependencies before moving a prefab into a game. Extract visual instances and use the destination project's effect player for emission and cleanup. Keep unrelated camera, Lighting, and gameplay behavior out of the port.
4. Preserve Asset IDs and verify that required textures, meshes, and audio load in the destination experience. Keep source art and permission records in the project library. Publish or share assets according to their license and ownership.
5. If the library lacks a texture, use the [mockup and texture workflow](vfx-textures.md#generated-textures-from-a-mockup). For ground impacts, use the [ground-matched rocks reference](vfx-ground-rocks.md) alongside the chosen effect.
