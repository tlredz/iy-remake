-- Gives a tool that moves you to the spot you click: stands above it and keeps your facing (same as mouseteleport)
local function giveTool(self, name: string, moveTo: (CFrame) -> ())
	local backpack = self.localPlayer:FindFirstChildOfClass("Backpack")
	if not backpack then
		self:notify(name, "your backpack is not loaded")
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = name
	tool.RequiresHandle = false
	tool.Parent = backpack

	self:connect(tool.Activated, function()
		local root = self.playerService:getRootPart()
		local mouse = self.playerService:getMouse()
		if not (root and mouse.Hit) then return end

		local target = mouse.Hit.Position + Vector3.new(0, 3, 0)
		moveTo(CFrame.new(target) * (root.CFrame - root.CFrame.Position))
	end)
end

return {
	{
		action = "teleporttool|tptool",
		description = "Gives you a teleport tool",
		run = function(self)
			giveTool(self, "Teleport Tool", function(target)
				self.playerService:teleportTo(target)
			end)
		end
	},
	{
		action = "tweenteleporttool|tweentptool|ttptool",
		description = "Gives you a teleport tool that tweens (uses tweenspeed)",
		run = function(self)
			giveTool(self, "Tween Teleport Tool", function(target)
				self.playerService:tweenTeleportTo({
					target = target,
					speed = self.privateEnv.tweenSpeed
				})
			end)
		end
	}
}
