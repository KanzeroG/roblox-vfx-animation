# R15 combat recipes

The pose format, joints and checks are in
[character-animation.md](../character-animation.md). `Weapon`
needs the rigging in [Props](../character-animation.md#props).

### Lunge (one shot, with a weapon, `--grounded`)

```json
{ "name": "Lunge", "rig": "R15", "priority": "Action", "keyframes": [
  { "time": 0, "joints": { "Root": { "position": [0, 0, 0] }, "Waist": { "rotation": [0, 0, 0] }, "LeftHip": { "aimAt": [-0.5, -2.93, 0] }, "RightHip": { "aimAt": [0.5, -2.93, 0] }, "RightShoulder": { "aim": [0.2, -0.8, 0.6] }, "RightElbow": { "bend": 50 }, "Weapon": { "rotation": [0, 0, 0] } } },
  { "time": 0.1, "joints": { "Root": { "position": [0, -0.2, 0.2], "rotation": [0, 12, 0] }, "LeftHip": { "aimAt": [-0.6, -2.6, 0.3] }, "RightHip": { "aimAt": [0.55, -2.6, -0.45] } } },
  { "time": 0.2, "name": "Coil", "joints": { "Root": { "position": [0, -0.5, 0.4], "rotation": [0, 25, 0] }, "Waist": { "rotation": [0, 15, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.6] }, "RightHip": { "aimAt": [0.6, -2.93, -0.9] }, "RightShoulder": { "aim": [0.6, -0.3, -0.5] }, "RightElbow": { "bend": 90 }, "Weapon": { "rotation": [-90, 0, 0] } } },
  { "time": 0.32, "joints": { "Root": { "position": [0, -0.8, -0.6], "rotation": [-10, -10, 0] }, "Waist": { "rotation": [-10, -10, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.6] }, "RightHip": { "aimAt": [0.6, -2.93, -0.9] }, "RightShoulder": { "aim": [0.1, 0.05, 1] }, "RightElbow": { "bend": 5 }, "Weapon": { "rotation": [-90, 0, 0] } }, "markers": [{ "name": "Hit" }] },
  { "time": 0.75, "easing": { "style": "CubicV2", "direction": "InOut" }, "joints": { "Root": { "position": [0, -0.35, 0], "rotation": [0, 15, 0] }, "Waist": { "rotation": [0, 0, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.6] }, "RightHip": { "aimAt": [0.6, -2.93, -0.9] }, "RightShoulder": { "aim": [0.3, -0.6, 0.8] }, "RightElbow": { "bend": 40 }, "Weapon": { "rotation": [-40, 0, 0] } } }
] }
```

A thrust from a low stance. The feet step out to a wide stance, lifted on the
way, and stay planted from `Coil` to the end while the body drops, twists and
drives forward; `Hit` fires with the arm and blade straight out. The recovery
rises to a guard over the same planted feet.

- To lunge deeper, lower `Root` further at `Hit`; if a leg cannot reach its
  point, the error says by how much.
- Mirror it for the left side by swapping the feet's `right` signs.

### Slash (one shot, with a weapon)

```json
{ "name": "Slash", "rig": "R15", "priority": "Action", "keyframes": [
  { "time": 0, "joints": { "Waist": { "rotation": [0, 0, 0] }, "RightShoulder": { "aim": [0.2, -0.8, 0.6] }, "RightElbow": { "bend": 50 }, "Weapon": { "rotation": [0, 0, 0] } } },
  { "time": 0.25, "name": "WindUp", "joints": { "Waist": { "rotation": [0, 30, 0] }, "RightShoulder": { "aim": [0.4, 1, 0.2], "bendToward": [0, 0, -1] }, "RightElbow": { "bend": 70 }, "Weapon": { "rotation": [0, 0, 0] } } },
  { "time": 0.37, "joints": { "Waist": { "rotation": [0, -5, 0] }, "RightShoulder": { "aim": [0.15, 0, 1], "bendToward": [0, 1, 0] }, "RightElbow": { "bend": 10 }, "Weapon": { "rotation": [-95, 0, 0] } }, "markers": [{ "name": "Hit" }] },
  { "time": 0.47, "easing": { "style": "CubicV2", "direction": "Out" }, "joints": { "Waist": { "rotation": [0, -30, 0] }, "RightShoulder": { "aim": [-0.4, -0.6, 0.7], "bendToward": [0, 1, 0.3] }, "RightElbow": { "bend": 15 }, "Weapon": { "rotation": [-70, 0, 0] } } },
  { "time": 0.8, "joints": { "Waist": { "rotation": [0, 0, 0] }, "RightShoulder": { "aim": [0.2, -0.8, 0.6] }, "RightElbow": { "bend": 50 }, "Weapon": { "rotation": [0, 0, 0] } } }
] }
```

An overhead chop. The ready guard holds the blade up in front. The wind-up
lifts the arm with the elbow folding back, so the blade hangs down the back,
and twists the waist right. The swing brings the arm forward over the top
while `Weapon` snaps the blade out along the arm; the `Hit` marker fires when
the blade is level in front of the chest. The follow-through carries it low
with `CubicV2 Out`, and the last key returns to the guard.

- To swing faster, shrink the gap between the wind-up and `Hit`. Below about
  0.08 s the shoulder passes the velocity check's 2500°/s; waive `velocity`
  when that snap is meant. `Weapon` has its own limit of 7200°/s, so a fast
  flick of the blade alone needs no waiver.
- For a thrust, keep the arm aimed forward and move `Weapon` to `[-90, 0, 0]`.

### ShadowWhip (one shot, multi-beat VFX markers, `--grounded`)

```json
{ "name": "ShadowWhipR15", "rig": "R15", "priority": "Action2", "easing": { "style": "CubicV2", "direction": "InOut" }, "keyframes": [
  { "time": 0, "joints": { "Root": { "position": [0, 0, 0], "rotation": [0, 0, 0] }, "Waist": { "rotation": [0, 0, 0] }, "Neck": { "rotation": [0, 0, 0] }, "LeftHip": { "aimAt": [-0.55, -2.93, 0] }, "RightHip": { "aimAt": [0.55, -2.93, 0] }, "LeftShoulder": { "aim": [-0.15, -1, 0.1] }, "LeftElbow": { "bend": 12 }, "RightShoulder": { "aim": [0.15, -1, 0.1] }, "RightElbow": { "bend": 12 } } },
  { "time": 0.35, "name": "Charge", "markers": [{ "name": "Charge", "value": "ground" }], "joints": { "Root": { "position": [0, -0.35, 0], "rotation": [-6, 0, 0] }, "Waist": { "rotation": [-8, 0, 0] }, "Neck": { "rotation": [12, 0, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-0.85, -0.35, 0.35] }, "LeftElbow": { "bend": 55 }, "RightShoulder": { "aim": [0.85, -0.35, 0.35] }, "RightElbow": { "bend": 55 } } },
  { "time": 0.95, "name": "Cast", "markers": [{ "name": "Cast", "value": "tendrils" }], "joints": { "Root": { "position": [0, -0.25, 0], "rotation": [-4, 15, 0] }, "Waist": { "rotation": [-6, 12, 0] }, "Neck": { "rotation": [8, -22, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-0.45, -0.75, -0.35] }, "LeftElbow": { "bend": 40 }, "RightShoulder": { "aim": [0.15, 0.1, 1] }, "RightElbow": { "bend": 10 } } },
  { "time": 1.65, "name": "WhipRight", "easing": { "style": "CubicV2", "direction": "Out" }, "markers": [{ "name": "WhipRight", "value": "slam" }], "joints": { "Root": { "position": [0, -0.3, 0], "rotation": [-5, -24, 0] }, "Waist": { "rotation": [-6, -20, 0] }, "Neck": { "rotation": [8, 34, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-0.4, -0.6, 0.4] }, "LeftElbow": { "bend": 45 }, "RightShoulder": { "aim": [1, 0.15, 0.35] }, "RightElbow": { "bend": 12 } } },
  { "time": 2.45, "name": "WhipLeft", "easing": { "style": "CubicV2", "direction": "Out" }, "markers": [{ "name": "WhipLeft", "value": "slam" }], "joints": { "Root": { "position": [0, -0.3, 0], "rotation": [-5, 24, 0] }, "Waist": { "rotation": [-6, 20, 0] }, "Neck": { "rotation": [8, -34, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-1, 0.15, 0.35] }, "LeftElbow": { "bend": 12 }, "RightShoulder": { "aim": [-0.25, 0.05, 0.9] }, "RightElbow": { "bend": 35 } } },
  { "time": 2.95, "name": "Raise", "joints": { "Root": { "position": [0, -0.1, 0], "rotation": [6, 0, 0] }, "Waist": { "rotation": [10, 0, 0] }, "Neck": { "rotation": [-8, 0, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-0.6, 0.95, 0.35] }, "LeftElbow": { "bend": 25 }, "RightShoulder": { "aim": [0.6, 0.95, 0.35] }, "RightElbow": { "bend": 25 } } },
  { "time": 3.35, "name": "Slam", "easing": { "style": "CubicV2", "direction": "Out" }, "markers": [{ "name": "Slam", "value": "heavy" }], "joints": { "Root": { "position": [0, -0.45, 0], "rotation": [-12, 0, 0] }, "Waist": { "rotation": [-18, 0, 0] }, "Neck": { "rotation": [16, 0, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-0.35, -0.75, 0.7] }, "LeftElbow": { "bend": 18 }, "RightShoulder": { "aim": [0.35, -0.75, 0.7] }, "RightElbow": { "bend": 18 } } },
  { "time": 4.05, "name": "Release", "easing": { "style": "CubicV2", "direction": "Out" }, "markers": [{ "name": "Release", "value": "scatter" }], "joints": { "Root": { "position": [0, -0.15, 0], "rotation": [8, 0, 0] }, "Waist": { "rotation": [10, 0, 0] }, "Neck": { "rotation": [-8, 0, 0] }, "LeftHip": { "aimAt": [-0.7, -2.93, 0.25] }, "RightHip": { "aimAt": [0.7, -2.93, -0.25] }, "LeftShoulder": { "aim": [-1, 0.25, 0.25] }, "LeftElbow": { "bend": 15 }, "RightShoulder": { "aim": [1, 0.25, 0.25] }, "RightElbow": { "bend": 15 } } },
  { "time": 4.7, "joints": { "Root": { "position": [0, 0, 0], "rotation": [0, 0, 0] }, "Waist": { "rotation": [0, 0, 0] }, "Neck": { "rotation": [0, 0, 0] }, "LeftHip": { "aimAt": [-0.55, -2.93, 0] }, "RightHip": { "aimAt": [0.55, -2.93, 0] }, "LeftShoulder": { "aim": [-0.15, -1, 0.1] }, "LeftElbow": { "bend": 12 }, "RightShoulder": { "aim": [0.15, -1, 0.1] }, "RightElbow": { "bend": 12 } } }
] }
```

A six-beat ability cast designed to drive `templates/vfx/bind.lua`
([anim-vfx-sync.md](../anim-vfx-sync.md)): `Charge` starts a ground aura, `Cast`
fires tendrils, `WhipRight` and `WhipLeft` sweep targets side to side, `Slam`
triggers a heavy finisher burst and hitstop, and `Release` scatters targets and
fades sustained VFX.
