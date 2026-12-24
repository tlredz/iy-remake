local MOVE_KEYS = {
	[Enum.KeyCode.Comma] = -1,
	[Enum.KeyCode.Period] = 1,
}

return {
	{
		client = true,
		platform = "PC",
		action = "alignmentkeys",
		description = "Enables the left and right alignment keys (comma and period) (PC)",
		run = function(self)
			if self:isRunning("alignmentkeys") then
				self:notify("Alignment Keys", "already enabled")
				return
			end
			
			self:run("unalignmentkeys")
			local garbage = self:createGarbage("alignmentkeys")
			
			garbage.akConn = self:connect(self.robloxServices.UserInputService.InputBegan, function(inp, processed)
				if processed then return end
				
				local direction = MOVE_KEYS[inp.KeyCode]
				if not direction then return end
				
				local camera = self.playerService:getCamera()
				if not camera then return end
				
				camera:PanUnits(direction)
			end)
			
			garbage.akEmotes = self.starterGui:GetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu)
			self.starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
		end
	},
	{
		client = true,
		action = "unalignmentkeys|noalignmentkeys",
		description = "Disables the alignment keys",
		run = function(self)
			local garbage = self:collectGarbage("alignmentkeys")
			if not garbage then return end
			
			if garbage.akEmotes ~= nil then
				self.starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, garbage.akEmotes)
			end
			
			garbage.akConn:Disconnect()
		end
	}
}