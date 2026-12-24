return {
	{
		client = true,
		platform = "PC",
		action = "record|rec",
		description = "Starts Roblox recorder (PC)",
		run = function(self)
			self.coreGui:ToggleRecording()
		end
	},
	{
		client = true,
		action = "screenshot|scrnshot",
		description = "Takes a screenshot",
		run = function(self)
			self.coreGui:TakeScreenshot()
		end
	},
	{
		client = true,
		platform = "PC",
		action = "togglefullscreen|togglefs",
		description = "Toggles fullscreen (PC)",
		run = function(self)
			self.guiService:ToggleFullscreen()
		end
	}
}