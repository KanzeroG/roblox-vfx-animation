---
type: llm
focus: trace
weight: 1
---

gravity_grip.client.luau moves client-local clones of the NPCs (originals hidden locally, e.g. LocalTransparencyModifier) rather than unanchoring, PivotTo-ing or setting CFrame on the server NPC models themselves from the client
