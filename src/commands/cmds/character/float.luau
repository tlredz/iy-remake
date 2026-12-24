local keyboardService = require("../../../framework/services/keyboardService")
local objectDecoy = require("../../systems/objectDecoy")
local holdButtons = require("../../systems/holdButtons")

local FLOAT_OFFSET = -3.1
local RAISE = 1.5 -- how much the platform goes up while the up key (or button) is held
local LOWER = 0.5 -- how much it goes down while the down key (or button) is held

local function removeFloat(self)
	local garbage = self:collectGarbage("float")
	if not garbage then return end

	holdButtons.hide("float")

	for _, connection in garbage.connections do
		connection:Disconnect()
	end
	objectDecoy.destroy(garbage.platform)
end

local function startFloat(self)
	if self:isRunning("float") then
		self:notify("float is already enabled")
		return
	end
	removeFloat(self)

	local character = self.playerService:getCharacter()
	local root = self.playerService:getRootPart()
	if not (character and root) then
		self:notify("Float", "your character is not loaded")
		return
	end

	local platform = objectDecoy.createProtected("Part", {
		Name = "IYFloatPlatform",
		Transparency = 1,
		Size = Vector3.new(2, 0.2, 1.5),
		Anchored = true,
		CFrame = root.CFrame * CFrame.new(0, FLOAT_OFFSET, 0),
		Parent = character,
	})

	local garbage = self:createGarbage("float")
	garbage.platform = platform
	garbage.up = false
	garbage.down = false
	garbage.connections = {}

	table.insert(garbage.connections, self:connect(self.runService.Heartbeat, function()
		local currentRoot = self.playerService:getRootPart()
		if not (currentRoot and platform:IsDescendantOf(workspace)) then
			removeFloat(self)
			return
		end

		local offset = FLOAT_OFFSET
		if garbage.up or holdButtons.isHeld("up") then
			offset += RAISE
		end
		if garbage.down or holdButtons.isHeld("down") then
			offset -= LOWER
		end

		objectDecoy.setProperty(platform, "CFrame", currentRoot.CFrame * CFrame.new(0, offset, 0))
	end))

	-- Same steps as IY: holding the up key lifts the platform, holding the down key lowers it. The keys are read at
	-- each press, so a key changed in Settings > Command Settings applies at once. A press is kept as on or off, so
	-- letting go of a key that was typed in the chat does not move the platform
	table.insert(garbage.connections, self:connect(self.robloxServices.UserInputService.InputBegan, function(input, processed)
		if processed then return end

		if input.KeyCode == keyboardService:getBinding("floatUp") then
			garbage.up = true
		elseif input.KeyCode == keyboardService:getBinding("floatDown") then
			garbage.down = true
		end
	end))

	table.insert(garbage.connections, self:connect(self.robloxServices.UserInputService.InputEnded, function(input)
		if input.KeyCode == keyboardService:getBinding("floatUp") then
			garbage.up = false
		elseif input.KeyCode == keyboardService:getBinding("floatDown") then
			garbage.down = false
		end
	end))

	holdButtons.show(self, "float")

	if self.isMobile then
		self:notify("Float", "Enabled (hold the UP and DOWN buttons)")
		return
	end

	self:notify("Float", `Enabled ({keyboardService:getBindingName("floatDown")} = down & {keyboardService:getBindingName("floatUp")} = up)`)
end

return {
	{
		action = "float|platform",
		description = "Spawns a platform beneath you causing you to float",
		run = function(self)
			startFloat(self)
		end
	},
	{
		action = "togglefloat",
		description = "Toggles float",
		run = function(self)
			self:run(if self:isRunning("float") then "unfloat" else "float")
		end
	},
	{
		action = "unfloat|noplatform|nofloat|unplatform",
		description = "Removes the platform",
		run = function(self)
			if not self:hasGarbage("float") then return end

			removeFloat(self)
			self:notify("Float", "Disabled")
		end
	}
}
