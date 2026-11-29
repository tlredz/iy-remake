-- Reads the movement input for fly, vehiclefly and cfly.
-- read returns the direction, flat and unit length in the world (zero when there is no input),
-- and the intensity, from 0 to 1: how far the input is pushed.
-- A phone thumbstick gives its real distance from the middle, so a light push moves slower, the same as walking.
-- Keyboard and other all-or-nothing input count as full (1). If the controls are not found, MoveDirection decides.

local localPlayer = require("../../framework/services/localPlayer")

local moveInput = {}

local cachedControls = nil

-- The ControlModule of the player's PlayerModule, which knows the raw input of the thumbstick.
local function getControls()
	if cachedControls then return cachedControls end

	local scripts = localPlayer:FindFirstChild("PlayerScripts")
	local playerModule = scripts and scripts:FindFirstChild("PlayerModule")
	if not playerModule then return nil end

	local ok, controls = pcall(function()
		return require(playerModule):GetControls()
	end)
	if ok and controls then
		cachedControls = controls
		return controls
	end
	return nil
end

-- The horizontal part of a vector, as a unit vector, or zero when there is none.
local function flatUnit(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude == 0 then
		return Vector3.zero
	end
	return flat.Unit
end

function moveInput.read(humanoid: Humanoid): (Vector3, number)
	local direction = flatUnit(humanoid.MoveDirection)

	local controls = getControls()
	if controls and controls.GetMoveVector then
		local stick = controls:GetMoveVector()
		if stick.Magnitude > 0 then
			return direction, math.min(stick.Magnitude, 1)
		end
	end

	if direction.Magnitude > 0 then
		return direction, 1
	end
	return direction, 0
end

return moveInput
