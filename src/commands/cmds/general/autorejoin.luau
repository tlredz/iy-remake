local COOLDOWN = 5 -- seconds: a rejoin that fails shows an error too, which would start another one right away

return {
	{
		action = "autorejoin|autorj",
		description = "Automatically rejoins the server if you get kicked/disconnected",
		run = function(self)
			if self:isRunning("autorejoin") then
				self:notify("Auto Rejoin", "already enabled")
				return
			end

			self:collectGarbage("autorejoin")

			local garbage = self:createGarbage("autorejoin")
			local lastRejoin = -math.huge

			garbage.connection = self:connect(self.guiService.ErrorMessageChanged, function()
				if os.clock() - lastRejoin < COOLDOWN then return end

				lastRejoin = os.clock()
				self:run("rejoin")
			end)

			self:notify("Auto Rejoin", "enabled")
		end
	},
	{
		action = "unautorejoin|unautorj",
		description = "Disables autorejoin",
		run = function(self)
			local garbage = self:collectGarbage("autorejoin")
			if not garbage then return end

			garbage.connection:Disconnect()
			self:notify("Auto Rejoin", "disabled")
		end
	}
}
