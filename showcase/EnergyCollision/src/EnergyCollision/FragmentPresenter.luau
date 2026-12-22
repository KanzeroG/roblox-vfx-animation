--!strict
-- Pooled debris. A few chips orbit the clash and are pulled into the core;
-- the full pool is thrown by the burst, tumbles, lands and fades.
-- Paths are closed-form, so the frame rate cannot change them.

local EasingUtil = require(script.Parent.EasingUtil)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors
local hash, ramp, smooth = EasingUtil.Hash, EasingUtil.Ramp, EasingUtil.Smooth

local CHIPS = 46
local DRAG = 1.5
local FADE_FROM, FADE_TO = 5.1, 7.2
local SHAPES = { "WedgePart", "CornerWedgePart", "Part" }

local FragmentPresenter = {}
FragmentPresenter.__index = FragmentPresenter

function FragmentPresenter.new(rig: BasePart)
	local count = Config.FragmentCount
	local parts, frames, data = table.create(count), table.create(count), table.create(count)
	for i = 1, count do
		local part = Instance.new(SHAPES[i % #SHAPES + 1]) :: BasePart
		local scale = 0.35 + 1.5 * hash(i * 9.1) ^ 3
		part.Name = "Fragment"
		part.Size = Vector3.new(scale, scale * (0.3 + 0.5 * hash(i * 2.9)), scale * (0.7 + 1.3 * hash(i * 6.3)))
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		if i % 4 == 0 then
			part.Material = Enum.Material.Neon
			part.Color = if i % 8 == 0 then Colors.Magenta else Colors.Violet
		else
			part.Material = Enum.Material.SmoothPlastic
			part.Color = Color3.fromRGB(38, 26, 62)
			part.Reflectance = 0.15
		end
		part.CFrame = rig.CFrame
		part.Parent = rig

		local angle = hash(i * 3.7) * math.pi * 2
		local depth = hash(i * 5.9) * 1.7 - 0.75
		parts[i] = part
		frames[i] = rig.CFrame
		data[i] = {
			Dir = Vector3.new(math.cos(angle), math.sin(angle) * 0.85, depth).Unit,
			Speed = 25 + 130 * hash(i * 7.3) ^ 1.4,
			Axis = Vector3.new(hash(i) - 0.5, hash(i + 0.3) - 0.5, hash(i + 0.6) - 0.5).Unit,
			Turn = 3 + 12 * hash(i * 1.3),
			Orbit = 10 + 22 * hash(i * 8.7),
			Fade = hash(i * 4.1) * 1.2,
			Shown = 1,
		}
	end
	return setmetatable({ Parts = parts, Frames = frames, Data = data, Awake = false }, FragmentPresenter)
end

local function setShown(part: BasePart, item, transparency: number)
	if item.Shown ~= transparency then
		item.Shown = transparency
		part.Transparency = transparency
	end
end

function FragmentPresenter:Update(t: number, view)
	local clash = t > Config.Impact and t < Config.Core
	local burst = t >= Config.Burst and t < FADE_TO
	if not (clash or burst) then
		if self.Awake then
			self.Awake = false
			for i, part in self.Parts do
				setShown(part, self.Data[i], 1)
			end
		end
		return
	end
	self.Awake = true

	local origin, frames = view.Origin, self.Frames
	local since = t - (if burst then Config.Burst else Config.Impact)
	local travel = (1 - math.exp(-DRAG * since)) / DRAG
	local pull = 1 - smooth(ramp(t, Config.Compress - 0.1, Config.Core))
	local floor = -view.Height + 0.25
	for i, item in self.Data do
		local part = self.Parts[i]
		if burst then
			local p = item.Dir * (item.Speed * travel + 1)
			local y = math.max(p.Y - 3.2 * since * since, floor)
			local turn = item.Turn * travel * 1.6
			frames[i] = origin * CFrame.new(p.X, y, p.Z) * CFrame.fromAxisAngle(item.Axis, turn)
			setShown(part, item, smooth(ramp(t, FADE_FROM + item.Fade * 0.6, FADE_FROM + 0.8 + item.Fade)))
		elseif i <= CHIPS then
			local reach = item.Orbit * EasingUtil.OutCubic(ramp(since, 0, 0.5)) * pull
			local swirl = CFrame.fromAxisAngle(Vector3.zAxis, since * 1.2)
			frames[i] = origin
				* CFrame.new(swirl * (item.Dir * reach))
				* CFrame.fromAxisAngle(item.Axis, item.Turn * since)
			setShown(part, item, if pull < 0.05 then 1 else 0)
		else
			setShown(part, item, 1)
		end
	end
	workspace:BulkMoveTo(self.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return FragmentPresenter
