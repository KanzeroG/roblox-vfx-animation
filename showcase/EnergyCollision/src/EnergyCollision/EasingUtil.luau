--!strict
-- Pure easing and seeded-random helpers for the timeline. No engine objects.

local EasingUtil = {}

function EasingUtil.Ramp(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

function EasingUtil.Smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Rises over [a, b], holds, then falls over [c, d].
function EasingUtil.Window(t: number, a: number, b: number, c: number, d: number): number
	if t <= a or t >= d then
		return 0
	end
	return EasingUtil.Smooth(EasingUtil.Ramp(t, a, b)) * (1 - EasingUtil.Smooth(EasingUtil.Ramp(t, c, d)))
end

function EasingUtil.InExpo(x: number, power: number): number
	return (math.exp(power * x) - 1) / (math.exp(power) - 1)
end

function EasingUtil.OutExpo(x: number, power: number): number
	return (1 - math.exp(-power * x)) / (1 - math.exp(-power))
end

function EasingUtil.OutCubic(x: number): number
	return 1 - (1 - x) ^ 3
end

function EasingUtil.OutBack(x: number, overshoot: number): number
	local y = x - 1
	return 1 + (overshoot + 1) * y * y * y + overshoot * y * y
end

function EasingUtil.Lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end

-- Deterministic hash in [0, 1). The same seed gives the same look every loop.
function EasingUtil.Hash(n: number): number
	local s = math.sin(n * 127.1 + 311.7) * 43758.5453
	return s - math.floor(s)
end

return EasingUtil
