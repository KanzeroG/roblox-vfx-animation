# Energy Collision

Looping 8-second world VFX: a crimson and an electric orb charge, collide, compress and burst.
Client-side, no ViewportFrame, no UI.

| Seconds | Phase |
|---|---|
| 0 - 1.5 | Formation |
| 1.5 - 2.8 | Acceleration |
| 2.8 - 4 | Collision, then the held breath |
| 4 - 5.5 | Explosion |
| 5.5 - 8 | Aftermath; the frame is empty from 7.7, so the loop has no seam |

```lua
local effect = EnergyCollision.new({ Origin = CFrame.new(0, 24, -220) })
effect:Play()    -- start, or resume after Stop
effect:Stop()    -- pause, hide everything, give the camera and lighting back
effect:Reset()   -- back to 0 seconds
effect:Destroy() -- remove every instance and connection
```

Options: `Origin`, `Height` (Origin to ground, 24), `Parent`, `CinematicCamera` (true),
`DimWorld` (true), `Looped` (true). For review, `effect:HoldAt(4.4)` plays up to that second and
freezes; `effect:HoldAt(nil)` carries on.

Timing, sizes and colours are in `TimelineConfig`; each phase has its own `*Presenter`.

## Textures

`Textures/Raw` came from Codex; `Textures` holds the white + alpha versions made in PhotoCraft and
Python. Beam art is stored upright because a Beam runs along its texture's vertical axis.

`TextureConfig` points at `rbxasset://textures/vfx-preview/...`, a **local preview that only works on
the computer that staged it**. Before publishing, upload `Textures/*.png` and replace the addresses
with `rbxassetid://` ids.
