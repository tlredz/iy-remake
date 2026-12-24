-- Use2022Materials cannot be set by a script, so it goes through sethiddenproperty (same as IY)
local function setMaterials(self, enabled: boolean)
	local sethiddenproperty = self:expectExploit("sethiddenproperty")
	if sethiddenproperty then
		sethiddenproperty(self.rbxServices.MaterialService, "Use2022Materials", enabled)
	end
end

return {
	{
		client = true,
		action = "use2022materials|2022materials",
		description = "Enables 2022 material textures",
		run = function(self)
			setMaterials(self, true)
		end
	},
	{
		client = true,
		action = "unuse2022materials|un2022materials",
		description = "Disables 2022 material textures",
		run = function(self)
			setMaterials(self, false)
		end
	}
}
