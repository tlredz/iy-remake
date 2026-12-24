return {
	client = true,
	platform = "PC",
	action = "enableshiftlock|enablesl|shiftlock",
	description = "Enables the shift lock option (PC)",
	run = function(self)
		local player = self.localPlayer
		player.DevEnableMouseLock = true

		-- Keeps it on, in case the game turns it off
		if self:isRunning("shiftlock") then return end

		self:collectGarbage("shiftlock")
		local garbage = self:createGarbage("shiftlock")
		garbage.connection = self:connect(player:GetPropertyChangedSignal("DevEnableMouseLock"), function()
			player.DevEnableMouseLock = true
		end)

		self:notify("Shiftlock", "Shift lock should now be available")
	end
}
