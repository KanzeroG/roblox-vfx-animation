--!strict
-- Additive quads, lines and 3D rings built from pooled Beams.
-- A Beam's Brightness, width and attachments can be set each frame, so these
-- layers follow the timeline exactly. Brightness 0 fades without allocating a
-- NumberSequence per frame.

local SpriteFactory = {}

local HIDDEN = 0.004
local OPAQUE = NumberSequence.new(0)
local NEAREST = 0.45 -- How far a ring may reach toward the camera, of its distance.

-- ZOffset slides a beam toward the camera, which also magnifies it. Shrinking
-- the geometry by the same ratio keeps it where it was aimed on screen.
local function lensScale(view, zOffset: number): number
	return math.max(1 - zOffset / view.EyeDistance, 0.05)
end

local function newBeam(rig: BasePart, texture: string, zOffset: number, segments: number): Beam
	local beam = Instance.new("Beam")
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Texture = texture
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Transparency = OPAQUE
	beam.Segments = segments
	beam.CurveSize0 = 0
	beam.CurveSize1 = 0
	beam.ZOffset = zOffset
	beam.Enabled = false
	beam.Parent = rig
	return beam
end

local Sprite = {}
Sprite.__index = Sprite

function SpriteFactory.Sprite(rig: BasePart, texture: string, zOffset: number, color: ColorSequence)
	local a0 = Instance.new("Attachment")
	local a1 = Instance.new("Attachment")
	a0.Parent = rig
	a1.Parent = rig
	local beam = newBeam(rig, texture, zOffset, 1)
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = color
	return setmetatable({ A0 = a0, A1 = a1, Beam = beam, ZOffset = zOffset, Lift = 0, Shown = false }, Sprite)
end

function Sprite:Hide()
	if self.Shown then
		self.Shown = false
		self.Beam.Enabled = false
	end
end

-- A strip from p0 to p1 (rig space).
function Sprite:Line(view, p0: Vector3, p1: Vector3, width0: number, width1: number, brightness: number)
	if brightness < HIDDEN then
		self:Hide()
		return
	end
	local beam = self.Beam
	-- On a tall screen the camera stands far back and the ground would cut the
	-- big layers in half, so they are drawn nearer to the eye.
	local zOffset = self.ZOffset
	if zOffset > 0 and view.Lift ~= self.Lift then
		self.Lift = view.Lift
		beam.ZOffset = zOffset + view.Lift
	end
	local scale = lensScale(view, zOffset + self.Lift)
	self.A0.Position = p0 * scale
	self.A1.Position = p1 * scale
	beam.Width0 = width0 * scale
	beam.Width1 = width1 * scale
	beam.Brightness = brightness
	if not self.Shown then
		self.Shown = true
		beam.Enabled = true
	end
end

-- A camera-facing quad, turned by `angle` radians in the screen plane.
function Sprite:Quad(view, center: Vector3, halfWidth: number, halfHeight: number, angle: number, brightness: number)
	if brightness < HIDDEN then
		self:Hide()
		return
	end
	local offset = (view.Right * math.cos(angle) + view.Up * math.sin(angle)) * halfWidth
	self:Line(view, center - offset, center + offset, halfHeight * 2, halfHeight * 2, brightness)
end

local Ring = {}
Ring.__index = Ring

-- `weights` is the strength at each joint: equal weights make a closed ring,
-- falling weights make a comet that orbits when the ring spins.
function SpriteFactory.Ring(rig: BasePart, texture: string, zOffset: number, color: ColorSequence, weights: { number })
	local count = #weights
	local attachments, beams = table.create(count), table.create(count)
	for i = 1, count do
		local attachment = Instance.new("Attachment")
		attachment.Parent = rig
		attachments[i] = attachment
	end
	for i = 1, count do
		local beam = newBeam(rig, texture, zOffset, 28)
		beam.Attachment0 = attachments[i]
		beam.Attachment1 = attachments[i % count + 1]
		beam.Color = color
		beam.Transparency = NumberSequence.new(1 - weights[i], 1 - weights[i % count + 1])
		beams[i] = beam
	end
	return setmetatable({
		Attachments = attachments,
		Beams = beams,
		ZOffset = zOffset,
		Curves = table.create(#beams, 0),
		Handle = 4 / 3 * math.tan(math.pi / (2 * count)), -- Bezier handle for one arc.
		Shown = false,
	}, Ring)
end

function Ring:Hide()
	if self.Shown then
		self.Shown = false
		for _, beam in self.Beams do
			beam.Enabled = false
		end
	end
end

-- `frame` places the ring: it lies in the frame's XY plane. `wobble` bends the
-- radius per arc, for unstable waves.
function Ring:Draw(
	view,
	frame: CFrame,
	radius: number,
	width: number,
	spin: number,
	brightness: number,
	wobble: number?
)
	if brightness < HIDDEN then
		self:Hide()
		return
	end
	local count = #self.Beams
	-- A ring seen edge-on collapses into a bar with square ends: fade it there.
	local facing = math.abs(frame.ZVector:Dot((view.Eye - frame.Position).Unit))
	brightness *= math.clamp((facing - 0.12) / 0.2, 0, 1)

	local scale = lensScale(view, self.ZOffset)
	radius *= scale
	local place = frame.Rotation + frame.Position * scale
	-- Squash the depth of wide rings: an arc that swings past the camera would
	-- be cut off as a thick bar.
	local depth = radius * math.sqrt(math.max(1 - frame.ZVector.Z ^ 2, 0))
	local flat = math.min(1, NEAREST * view.EyeDistance / math.max(depth, 0.01))
	local bend, curves = wobble or 0, self.Curves
	for i, attachment in self.Attachments do
		local angle = spin + (i - 1) / count * math.pi * 2
		local reach = radius * (1 + bend * math.sin(i * 2.4 + spin * 3))
		local out = place.XVector * math.cos(angle) + place.YVector * math.sin(angle)
		local along = place.YVector * math.cos(angle) - place.XVector * math.sin(angle)
		out = Vector3.new(out.X, out.Y, out.Z * flat)
		along = Vector3.new(along.X, along.Y, along.Z * flat)
		local side = along:Cross(if math.abs(along.Unit.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
		attachment.CFrame = CFrame.fromMatrix(place.Position + out * reach, along.Unit, side.Unit)
		curves[i] = radius * self.Handle * along.Magnitude
	end
	for i, beam in self.Beams do
		beam.CurveSize0 = curves[i]
		beam.CurveSize1 = curves[i % count + 1]
		beam.Width0 = width * scale
		beam.Width1 = width * scale
		beam.Brightness = brightness
		if not self.Shown then
			beam.Enabled = true
		end
	end
	self.Shown = true
end

return SpriteFactory
