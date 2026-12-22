# Playback in game code

Load this when wiring a finished animation or effect into a game: loading
tracks, priorities, markers, blending, Server Authority, tweens and cleanup.
To design or build the effect itself, use [vfx-design.md](vfx-design.md) and
[vfx-craft.md](vfx-craft.md).

- [Load a track](#load-a-track)
- [Priorities and markers](#priorities-and-markers)
- [Blending](#blending)
- [Server Authority](#server-authority)
- [Tweens](#tweens)
- [Pooling and cleanup](#pooling-and-cleanup)
- [Imported effects](#imported-effects)
- [Checklist](#checklist)

## Load a track

Use the `Animator` under the character's `Humanoid`, or under an
`AnimationController` for other rigs. Keep asset IDs in configuration.

```luau
local function loadTrack(animator: Animator, assetId: string, priority: Enum.AnimationPriority): AnimationTrack
    local animation = Instance.new("Animation")
    animation.AnimationId = assetId
    local track = animator:LoadAnimation(animation)
    track.Priority = priority
    return track
end
```

Load when the character or prop is created, not in the input path. Preload only
what the next moment needs. The experience must have permission to use the
asset: preloading does not make an unavailable one valid. A missing asset
should leave the gameplay state valid and log a useful warning.

## Priorities and markers

`Core < Idle < Movement < Action < Action2 < Action3 < Action4`. Priority is
decided per joint, and tracks at the same priority blend by weight. Do not
compare the enum's numeric values: `Core` has a special one.

Time effects and sounds from markers, not from a guessed timestamp that breaks
when the animation is retuned:

```luau
local attack = loadTrack(animator, ATTACK_ID, Enum.AnimationPriority.Action)

local markerConnection = attack:GetMarkerReachedSignal("Impact"):Connect(function(value)
    Effects:PlayImpact(character, value)
end)

attack.Stopped:Once(function()
    markerConnection:Disconnect()
end)
attack:Play(0.08)
```

The marker must exist in the animation: `markers: [{ "name": "Impact" }]` on the
keyframe where the hit lands. A keyframe's `name` is not a marker. If the
attack can be restarted, clear its previous state before playing it again.

- `track:Play(fadeTime, weight, speed)` sets the initial controls;
  `AdjustSpeed` and `AdjustWeight` change them. `Speed`, `WeightCurrent` and
  `WeightTarget` are read-only, and there is no `.Weight`.
- Weight fades toward `WeightTarget`. To know a blend has settled, check
  `math.abs(track.WeightCurrent - track.WeightTarget) < 0.01`.
- `Stopped` fires on a natural end and on `Stop()`, even with a fade. `Ended`
  fires once the track no longer affects the pose. Clean up on `Ended`; chain
  gameplay on `Stopped`, and guard against the explicit stop.
- Use `DidLoop` to play exactly N cycles.
- A forward pass lasts `track.Length / track.Speed` at constant positive speed.
  `Length` is 0 until the track loads, so bound the wait. Speed 0 is a pause:
  do not divide by it.

## Blending

Use a short fade between locomotion states, and stop tracks that should no
longer contribute: one left playing at low weight is hard to debug later. Let
the state machine choose tracks, and let effects react to a named event such as
`Footstep` or `Impact`. The contact sound belongs to the same cue, since a
sharp hit with late audio feels weak.

## Server Authority

These apply to projects that use Roblox's Server Authority:

- Rollback or resimulation can stop or replace the visible track, so an
  `AnimationTrack` reference is not a lasting identity. Store the animation ID
  in state and find the current track with
  `Animator:GetPlayingAnimationTracks()` or
  `Animator:GetTrackByAnimationId()`.
- When an animation affects synchronized gameplay, put its control logic in a
  shared module and run it on client and server through
  `RunService:BindToSimulation()` (needs `Workspace.UseFixedSimulation`). Keep
  camera, particles and sound outside that callback.
- Predicted effects must be reversible, because the server can reject an impact
  the client already showed. Drive lasting presentation from synchronized
  state, and cancel it when rollback changes that state. A predicted effect
  never grants damage or rewards.

## Tweens

Cancel or replace the old tween when a state changes quickly, rather than
letting several compete, and do not start one every frame. `Completed` also
fires for a cancelled tween, so check the state before destroying a target
that another effect may now own:

```luau
tween.Completed:Once(function(playbackState)
    if playbackState == Enum.PlaybackState.Completed and flashPart.Parent then
        flashPart:Destroy()
    end
end)
```

A disposable one-shot part that nothing else reuses can be destroyed either way.

## Pooling and cleanup

Pool effects that fire constantly, such as muzzle flashes, hit sparks and
footsteps. Before reuse, reset the parent and enabled state, attachments,
transparency, color and size sequences, active tweens and connections, and the
expiry time.

- `Debris` is enough for a simple one-shot. Give an effect an owner object when
  it has several connections or can be cancelled early.
- To end a continuous emitter naturally, disable it, let its particles expire,
  then remove the owner.
- A beam or trail breaks if its attachments are destroyed or teleported first.
  Remove it together with its projectile or character.
- Restore whatever a camera or lighting effect changes, and keep it local to
  the player. Turning effects off must not change damage, movement or rewards.
- Budget the simultaneous view: test several players repeating the action near
  the camera on a mobile-class device, and scale secondary layers down before
  the contact cue.

## Imported effects

- A sequence of textures is not always a native flipbook. Decals, mesh frames
  or UI images may be advanced by a separate script, so check the object types
  before changing `ParticleEmitter.Flipbook*`.
- An `.rbxm` may hold only templates while the place file holds the playback
  code. Seeing it in a preview does not prove it plays after insertion.
- Treat imported scripts as untrusted: read them before running them. Check
  that the experience may use the textures, and recreate the idea with your own
  assets when reuse rights are unclear.

## Checklist

- [ ] Tracks load through an `Animator`, with a usable asset ID and a deliberate priority.
- [ ] Markers or named gameplay events drive synchronized effects and sound.
- [ ] Bursts have a bounded count and lifetime.
- [ ] Cancelled tweens, restarted attacks and early stops leave nothing behind.
- [ ] Every temporary instance, connection and task has an owner.
- [ ] The effect was tested in a real playtest on the target device class.
