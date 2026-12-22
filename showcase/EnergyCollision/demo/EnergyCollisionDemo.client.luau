--!strict
-- Standalone demo: builds the effect in the world and loops it forever.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local EnergyCollision = require(ReplicatedStorage:WaitForChild("EnergyCollision"))

-- Only the effect is on screen. CoreScripts may not be ready on the first try.
task.spawn(function()
	repeat
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
			StarterGui:SetCore("TopbarEnabled", false)
		end)
		task.wait(0.2)
	until ok
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- Set well behind the spawn, so the character stays out of the shot.
local STAGE_CENTER = Vector3.new(0, 0, -220)

-- A plain dark stage: the baseplate's grid would show in the light.
local stage = Instance.new("Part")
stage.Name = "EnergyCollisionStage"
stage.Anchored = true
stage.Size = Vector3.new(1000, 0.2, 400)
stage.CFrame = CFrame.new(STAGE_CENTER + Vector3.new(0, 0.1, 0))
stage.Color = Color3.fromRGB(70, 64, 90)
stage.Material = Enum.Material.SmoothPlastic
stage.Reflectance = 0.04
stage.Parent = workspace

local effect = EnergyCollision.new({
	Origin = CFrame.new(STAGE_CENTER + Vector3.new(0, 24, 0)),
	Height = 24,
})
effect:Play()
