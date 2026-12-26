local objectDecoy = require("../../systems/objectDecoy")
local holdButtons = require("../../systems/holdButtons")

local GARBAGE_NAME = "cframefly"
local DEFAULT_SPEED = 50

-- Stops the cframe fly and gives the character back. On a phone its buttons stay, to fly again with them.
local function pauseCFrameFly(self)
	holdButtons.setActive(GARBAGE_NAME, false)

	local garbage = self:collectGarbage(GARBAGE_NAME)
	if not garbage then return end

	garbage.connection:Disconnect()
	objectDecoy.setProperty(garbage.humanoid, "PlatformStand", false)
	garbage.head.Anchored = false
end

-- Stops it, and takes its buttons away
local function stopCFrameFly(self)
	pauseCFrameFly(self)
	holdButtons.hide(GARBAGE_NAME)
end

-- Moves the head with CFrame every frame, which bypasses some anti cheats and works on mobile.
local function startCFrameFly(self)
	pauseCFrameFly(self)

	local humanoid = self.playerService:getHumanoid()
	local character = self.playerService:getCharacter()
	local head = character and character:FindFirstChild("Head")
	if not (humanoid and head) then
		self:notify("cframefly", "your character is not loaded")
		return
	end

	objectDecoy.setProperty(humanoid, "PlatformStand", true)
	head.Anchored = true

	local garbage = self:createGarbage(GARBAGE_NAME)
	garbage.humanoid = humanoid
	garbage.head = head
	garbage.connection = self:connect(self.runService.Heartbeat, function(deltaTime)
		if not head:IsDescendantOf(workspace) then
			pauseCFrameFly(self)
			return
		end

		local speed = (self.privateEnv.cframeFlySpeed or DEFAULT_SPEED) * holdButtons.getBoost()
		local moveDirection = humanoid.MoveDirection :: Vector3 * (speed * deltaTime)
		
		local headCFrame = head.CFrame
		local cameraCFrame = workspace.CurrentCamera.CFrame
		local cameraOffset = headCFrame:ToObjectSpace(cameraCFrame).Position
		cameraCFrame = cameraCFrame * CFrame.new(-cameraOffset.X, -cameraOffset.Y, -cameraOffset.Z + 1)

		local cameraPosition = cameraCFrame.Position
		local headPosition = headCFrame.Position
		local objectSpaceVelocity = CFrame.new(cameraPosition, Vector3.new(headPosition.X, cameraPosition.Y, headPosition.Z)):VectorToObjectSpace(moveDirection)

		-- the arrow buttons of a phone
		local vertical = 0
		if holdButtons.isHeld("up") then
			vertical += speed * deltaTime
		end
		if holdButtons.isHeld("down") then
			vertical -= speed * deltaTime
		end

		head.CFrame = CFrame.new(headPosition + Vector3.yAxis * vertical) * (cameraCFrame - cameraPosition) * CFrame.new(objectSpaceVelocity)
	end)

	holdButtons.show(self, GARBAGE_NAME, {
		icon = "lucide-plane",
		label = "FLY",
		boost = true,
		start = function()
			startCFrameFly(self)
		end,
		pause = function()
			pauseCFrameFly(self)
		end,
		close = function()
			stopCFrameFly(self)
		end,
	})
end

return {
	{
		action = "cframefly|cfly",
		description = "Makes you fly, bypassing some anti cheats (works on mobile)",
		args = {
			kind = "number",
			name = "speed",
			optional = true
		},
		run = function(self, args)
			local speed = args:nextValue()
			if speed then
				self.privateEnv.cframeFlySpeed = speed
			end
			startCFrameFly(self)
		end
	},
	{
		action = "cframeflyspeed|cflyspeed",
		description = "Sets cfly speed",
		args = {
			kind = "number"
		},
		run = function(self, args)
			self.privateEnv.cframeFlySpeed = args:nextValue() or DEFAULT_SPEED
		end
	},
	{
		action = "uncframefly|uncfly",
		description = "Disables cfly",
		run = function(self)
			stopCFrameFly(self)
		end
	}
}
