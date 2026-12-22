---
tags: [skill-creator]
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write]
---

ledakan ungu aku dibikin dari Beam semua (FaceCamera = true), kamera 45 stud dari pusat. studio lagi ga nyambung jadi tolong diagnosa dari kode aja, tulis penyebab + perbaikan tiap masalah ke diagnosis.md:
1. pas meledak ada kedipan hijau sekejap, padahal semua warnanya ungu
2. waktu ZOffset layer depan aku naikin dari 0 ke 14 biar ga ketutup, layernya jadi kegedean dan geser
3. beberapa duri ledakan ujungnya kotak kayak batang, padahal teksturnya lancip
4. kadang efeknya jalan tapi kameranya balik ke pemain, terutama kalau baru spawn

```lua
camera.CameraType = Enum.CameraType.Scriptable -- sekali di awal
RunService.RenderStepped:Connect(function()
	local t = os.clock() - start
	camera.CFrame = path(t)
	cc.Brightness = flash(t) * 0.95
	cc.Saturation = 0.12 - stark(t) * 1.1 - flash(t) * 0.3 -- stark & flash 0..1, puncaknya bareng
	for _, s in spikes do
		s.a1.Position = s.dir * 30 * grow(t) -- dir acak ke segala arah, termasuk ke kamera
		s.beam.ZOffset = 14
	end
end)
```
