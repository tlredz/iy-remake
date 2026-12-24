local coreGuiTypeNames = {
	["inventory"] = Enum.CoreGuiType.Backpack,
	["leaderboard"] = Enum.CoreGuiType.PlayerList,
	["emotes"] = Enum.CoreGuiType.EmotesMenu
}

for _, item in Enum.CoreGuiType:GetEnumItems() do
	coreGuiTypeNames[string.lower(item.Name)] = item
end

-- The names shown by the autocomplete
local GUI_NAMES = { "reset" }
for name in coreGuiTypeNames do
	table.insert(GUI_NAMES, name)
end
table.sort(GUI_NAMES)

local function setCoreGui(self, name: string, enabled: boolean)
	if name == "reset" then
		self.starterGui:SetCore("ResetButtonCallback", enabled)
		return
	end
	
	local coreGuiType = coreGuiTypeNames[name]
	if coreGuiType then
		self.starterGui:SetCoreGuiEnabled(coreGuiType, enabled)
	end
end

return {
	{
		client = true,
		action = "enable",
		description = "Enables a CoreGui element (inventory, leaderboard, chat, reset, emotes...)",
		args = { kind = "string", name = "gui name", options = GUI_NAMES },
		run = function(self, args)
			setCoreGui(self, args:nextValue():lower(), true)
		end
	},
	{
		client = true,
		action = "disable",
		description = "Disables a CoreGui element (inventory, leaderboard, chat, reset, emotes...)",
		args = { kind = "string", name = "gui name", options = GUI_NAMES },
		run = function(self, args)
			setCoreGui(self, args:nextValue():lower(), false)
		end
	}
}
