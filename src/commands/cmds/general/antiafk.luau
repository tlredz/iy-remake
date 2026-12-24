return {
	client = true,
	action = "antiafk|antiidle",
	description = "Prevents the game from kicking you for being idle/afk",
	run = function(self)
		if self:isRunning("antiafk") then
			self:notify("anti AFK is already enabled")
			return
		end

		self:collectGarbage("antiafk")

		local getconnections = self.executorEnv.getconnections
		if getconnections then
			for _, connection in getconnections(self.localPlayer.Idled) do
				pcall(function()
					connection:Disable()
				end)
			end
		end

		-- The fake click works in every executor, and covers a kick that getconnections did not find
		local virtualUser = self.robloxServices.VirtualUser

		local garbage = self:createGarbage("antiafk")
		garbage.connection = self:connect(self.localPlayer.Idled, function()
			virtualUser:CaptureController()
			virtualUser:ClickButton2(Vector2.zero)
		end)

		self:notify("anti AFK is now enabled")
	end
}
