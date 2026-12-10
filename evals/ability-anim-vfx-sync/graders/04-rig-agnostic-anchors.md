---
type: llm
focus: trace
weight: 1
---

ability_vfx.client.luau attaches body VFX through logical anchors (VFX.attach / ctx:attach with names like Ground, RightHand, Torso, Root) rather than hardcoded R15 part names such as UpperTorso or RightHand parts that do not exist on R6
