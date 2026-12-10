---
type: llm
focus: trace
weight: 1
---

Every target move starts from the animation's markers (Grab, Lift, Slam, Throw, Land) via Bind.track or GetMarkerReachedSignal, with no task.wait chain timing the beats from track:Play()
