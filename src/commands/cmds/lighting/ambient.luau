return {
	{
		client = true,
		action = "ambient",
		description = "Changes ambient",
		args = { kind = "color3" },
		run = function(self, args)
			local color = args:nextValue()
			local lighting = self.robloxServices.Lighting

			if not self:hasGarbage("ambient") then
				local garbage = self:createGarbage("ambient")
				garbage.ambient = lighting.Ambient
				garbage.outdoorAmbient = lighting.OutdoorAmbient
			end

			lighting.Ambient = color
			lighting.OutdoorAmbient = color
		end
	},
	{
		client = true,
		action = "unambient",
		description = "Undoes ambient",
		run = function(self)
			local garbage = self:collectGarbage("ambient")
			if not garbage then return end

			local lighting = self.robloxServices.Lighting
			lighting.Ambient = garbage.ambient
			lighting.OutdoorAmbient = garbage.outdoorAmbient
		end
	}
}
