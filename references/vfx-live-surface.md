# Live surfaces: meshes that move, painted in code

Read this when a shape has to bend every frame and still carry a painting: a sea,
a long creature, a water crown, a cape, a tentacle. The mesh is an `EditableMesh`
whose vertices the client moves, and the painting is an `EditableImage` written
pixel by pixel. Nothing is uploaded. For a shape that never bends, use
[vfx-mesh-shapes.md](vfx-mesh-shapes.md).

Measured on 2026-12-24 in one Studio playtest of a sea naga cutscene: a 7,777
vertex sea, a 2,121 vertex body, fins, whiskers and six water crowns.

## Before you choose it

- **Published games need a switch.** `EditableMesh` fails there until the owner
  turns on **Allow Mesh / Image APIs** in Experience Settings → Security. Tell the
  user; do not change it for them.
- **It costs CPU every frame.** That scene took 11 to 20 ms per frame and recorded
  at 26 to 35 fps on a desktop. That suits a short cutscene, not an effect several
  players cast at once. For those, cut the vertex count hard or bake frames.

## Stay inside the client's memory budget

Edit mode, the server and plugins have no budget, so a build that works in Edit
can fail in a playtest with `Failed to create empty EditableMesh that was requested
due to reaching memory budget limits`. About 50 meshes failed; these three steps
made the same scene fit:

1. **Bake what stays still.** `CreateDataModelContentAsync` returns two values,
   the result first:

   ```lua
   local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
   assert(result == Enum.CreateContentResult.Success, tostring(result))
   mesh:Destroy()
   local part = AssetService:CreateMeshPartAsync(content)
   ```

   It works for an `EditableImage` too, so bake every painting.
2. **Make moving meshes `FixedSize`** with `CreateEditableMeshAsync(Content.fromObject(mesh),
   { FixedSize = true })`, then destroy the original. Look the vertex, UV and colour
   ids up again on the copy, by face and original position.
3. **Put many ribbons in one mesh.** Seventeen fins became one grid with the faces
   between fins left out.

Always run the first test in a playtest on the client, not only in Edit.

## Build and move it

- Build a grid. Give each vertex its own UV id and colour id, so `SetPosition`,
  `SetUV` and `SetColor` can all change it later.
- **Keep the part's size fixed.** Add two tiny triangles at plus and minus the
  largest reach before you create the MeshPart. The part then has a known size and
  centre while the shape moves inside it.
- Write `pose(t)` as a function of time only. You can hold any frame in Edit, take
  a screenshot, and replay the same motion every round.
- Scroll UVs for flow, and use vertex colour for light: a moon path on the sea, a
  shadow under the water, a dark underside on a body. Vertex colour multiplies the
  texture, so it can only darken. Bright light needs a Neon shell or a halo.
- Refresh distant rows every third frame. With that, the average fell from 20 to
  11 ms, although other parts changed in the same round.
- Paint flat tones with hard steps between them. A smooth gradient looks like
  plastic, and a contrast or saturation grade on top crushes the painted darks.

## Shapes that went wrong

- **Water that looks like ice.** Straight spikes with white faces read as crystals.
  Use about 12 rounded lobes that lean out and hook at the tip, a dark blue body, a
  thin white lip, and a life of about one second. Vary the height around the ring.
- **Light inside a body.** A Neon ring around the body looks like a bandage. Ending
  the shell under the skin and adding soft halos helped, but the critic still called
  it a hard-edged blob in the last round. Treat this one as unsolved.
