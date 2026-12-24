local FULLBRIGHT_PROPERTIES = {
	Brightness = 2,
	ClockTime = 14,
	FogEnd = 100000,
	GlobalShadows = false,
	OutdoorAmbient = Color3.fromRGB(128, 128, 128)
}

-- Keeps the lighting from before the first fullbright, for unfullbright
local function saveLighting(self)
	if self:hasGarbage("fullbright") then return end

	local lighting = self.robloxServices.Lighting
	local garbage = self:createGarbage("fullbright")

	for property in FULLBRIGHT_PROPERTIES do
		garbage[property] = lighting[property]
	end
end

local function applyFullbright(self)
	local lighting = self.robloxServices.Lighting

	for property, value in FULLBRIGHT_PROPERTIES do
		lighting[property] = value
	end
end

local function stopLoop(self)
	local garbage = self:collectGarbage("loopfullbright")
	if garbage then
		garbage.connection:Disconnect()
	end
end

return {
	{
		client = true,
		action = "fullbright|fb",
		description = "Makes the map brighter / more visible (CLIENT)",
		run = function(self)
			saveLighting(self)
			applyFullbright(self)
		end
	},
	{
		client = true,
		action = "loopfullbright|loopfb",
		description = "Makes the map brighter / more visible but looped (CLIENT)",
		run = function(self)
			stopLoop(self)
			saveLighting(self)

			local garbage = self:createGarbage("loopfullbright")
			garbage.connection = self:connect(self.runService.RenderStepped, function()
				applyFullbright(self)
			end)
		end
	},
	{
		client = true,
		action = "unloopfullbright|unloopfb",
		description = "Unloops fullbright",
		run = function(self)
			stopLoop(self)
		end
	},
	{
		client = true,
		action = "unfullbright|unfb",
		description = "Undoes fullbright (stops the loop too)",
		run = function(self)
			stopLoop(self)

			local lighting = self.robloxServices.Lighting
			for property, value in self:collectGarbage("fullbright") or {} do
				lighting[property] = value
			end
		end
	}
}
