--!strict
-- Tuning for the Energy Collision effect. Times are seconds, sizes are studs.

return {
	Duration = 8,

	-- Phase boundaries.
	Accelerate = 1.5,
	Impact = 2.8,
	Compress = 3.4,
	Core = 3.72,
	Burst = 4.0,
	Aftermath = 5.5,
	Clear = 7.7, -- Everything is dark from here to the end, so the loop seam is empty.

	-- Shape.
	OrbRadius = 9,
	OrbSpread = 19,
	FragmentCount = 200,

	-- Camera. The distance grows on narrow screens so both orbs stay in frame.
	FieldOfView = 50,
	HalfHeight = 21,
	MinHalfWidth = 33,
	CameraPitch = 5,
	CameraSway = 9,

	Colors = {
		Crimson = Color3.fromRGB(255, 22, 38),
		Ember = Color3.fromRGB(255, 120, 60),
		Electric = Color3.fromRGB(20, 95, 255),
		Ice = Color3.fromRGB(110, 205, 255),
		Violet = Color3.fromRGB(135, 35, 255),
		Magenta = Color3.fromRGB(255, 45, 205),
		Lavender = Color3.fromRGB(205, 165, 255),
		White = Color3.fromRGB(255, 255, 255),
	},
}
