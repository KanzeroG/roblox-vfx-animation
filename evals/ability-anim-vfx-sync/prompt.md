---
tags: [skill-creator]
max_turns: 30
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

game aku pake R6 avatar default. buatkan skill ultimate shadow slam lengkap: animasi R6 yang nge-charge, nge-cast tendril, lalu nge-slam, dan script client Luau yang nyambungin animasi itu ke VFX (ground aura, tendril ke target, slam burst, camera shake, hitstop) biar sinkron dan otomatis bersih kalau animasinya di-cancel/stun. studio lagi ga nyambung, jadi tulis animasi JSON-nya ke ability.json (cek pake animate.mjs --grounded biar lulus semua check), dan tulis script integrasi client-nya ke ability_vfx.client.luau.
