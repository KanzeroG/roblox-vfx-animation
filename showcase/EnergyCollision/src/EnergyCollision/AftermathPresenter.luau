--!strict
-- What is left: a butterfly of filaments, a horizontal wisp, and a dying point.

local EasingUtil = require(script.Parent.EasingUtil)
local SpriteFactory = require(script.Parent.SpriteFactory)
local TextureConfig = require(script.Parent.TextureConfig)
local Config = require(script.Parent.TimelineConfig)

local Colors = Config.Colors
local window = EasingUtil.Window

local AftermathPresenter = {}
AftermathPresenter.__index = AftermathPresenter

function AftermathPresenter.new(rig: BasePart)
	local violet, magenta = ColorSequence.new(Colors.Violet), ColorSequence.new(Colors.Magenta)
	return setmetatable({
		FilamentsA = SpriteFactory.Sprite(rig, TextureConfig.Filaments, 20, violet),
		FilamentsB = SpriteFactory.Sprite(rig, TextureConfig.Filaments, 20, magenta),
		WispA = SpriteFactory.Sprite(rig, TextureConfig.Wisp, 22, ColorSequence.new(Colors.Lavender)),
		WispB = SpriteFactory.Sprite(rig, TextureConfig.Wisp, 22, magenta),
		Haze = SpriteFactory.Sprite(rig, TextureConfig.Glow, 20, violet),
		Point = SpriteFactory.Sprite(rig, TextureConfig.Glow, 24, ColorSequence.new(Colors.Lavender)),
	}, AftermathPresenter)
end

function AftermathPresenter:Update(t: number, view)
	local R = view.Radius
	local s = math.max(t - Config.Burst, 0)
	local spread = EasingUtil.OutExpo(EasingUtil.Ramp(s, 0.2, 3.6), 3)
	local zero = Vector3.zero

	self.FilamentsA:Quad(
		view,
		zero,
		R * (0.7 + 0.75 * spread),
		R * (0.55 + 0.5 * spread),
		0.12,
		window(t, 4.4, 5.2, 5.7, 7.4) * 1.1
	)
	self.FilamentsB:Quad(
		view,
		zero,
		R * (0.5 + 0.7 * spread),
		R * (0.4 + 0.45 * spread),
		-0.2,
		window(t, 4.6, 5.4, 5.8, 7.1) * 0.7
	)

	-- Two wisps swim against each other, so the ribbon never holds one shape.
	local sway = math.sin(t * 1.7)
	self.WispA:Quad(
		view,
		Vector3.new(sway * 1.5, 0.6, 0),
		R * (0.75 + 0.2 * spread),
		R * (0.3 + 0.08 * sway),
		0.16,
		window(t, 4.8, 5.6, 6.3, 7.6) * 1.5
	)
	self.WispB:Quad(
		view,
		Vector3.new(-sway * 2, -0.8, 0),
		R * (0.65 + 0.25 * spread),
		R * (0.26 - 0.09 * sway),
		0.05,
		window(t, 5, 5.8, 6.0, 7.3) * 0.9
	)

	self.Haze:Quad(view, zero, R * 1.2, R * 0.7, 0.1, window(t, 4.6, 5.4, 5.8, 7.6) * 0.18)
	local dying = window(t, 4.8, 5.3, 6.2, Config.Clear)
	self.Point:Quad(view, zero, 3.2 * dying + 0.5, 3.2 * dying + 0.5, 0, dying * 4 * (1 + 0.15 * math.sin(t * 23)))
end

return AftermathPresenter
