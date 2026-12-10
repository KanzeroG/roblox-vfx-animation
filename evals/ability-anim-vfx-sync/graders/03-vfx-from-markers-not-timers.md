---
type: llm
focus: trace
weight: 1
---

ability_vfx.client.luau drives the aura, tendril, slam burst, camera shake and hitstop from marker callbacks (Bind.track or GetMarkerReachedSignal), with no task.wait/task.delay timers placed next to track:Play() to time the beats
