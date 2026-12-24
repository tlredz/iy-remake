-- /src/commands/systems/worldTap.luau

-- Runs a function each time the player clicks (computer) or taps (phone) the world, and not a button of the screen.
-- Used by clickdelete and clickteleport. The mouse follows the last touch, so mouse.Target and mouse.Hit are right on both.

local robloxServices = require("../../framework/services/rbxServices")

local UserInputService = robloxServices.UserInputService

local worldTap = {}

-- Returns the connections, for the command to disconnect
function worldTap.connect(self, onTap: () -> ()): { RBXScriptConnection }
	return {
		self:connect(UserInputService.TouchTapInWorld, function(_, processed: boolean)
			if not processed then
				onTap()
			end
		end),
		self:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
			if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
				onTap()
			end
		end),
	}
end

return worldTap
