local function unbind(self, tag)
	local garbage = self:collectGarbage(tag)
	if not garbage then return end
	
	for object, originalValue in garbage do
		object.Visible = originalValue
	end
	
	local binded = self:registerGarbage("bindedHideGuis")
	binded[tag] = nil
end

local function bind(self, tag, value)
	local binded = self:registerGarbage("bindedHideGuis")
	
	for key, _ in binded do
		unbind(self, key)
	end
	
	binded[tag] = true
	
	local garbage = self:createGarbage(tag)
	local playerGui = self.localPlayer.PlayerGui
	-- the thumbstick and the jump button of a phone: without them you could not move
	local touchGui = playerGui:FindFirstChild("TouchGui")
	
	for _, object in playerGui:GetDescendants() do
		if touchGui and object:IsDescendantOf(touchGui) then continue end
		
		if object:IsA("GuiObject") and object.Visible ~= value then
			local original = object.Visible
			object.Visible = value
			garbage[object] = original
		end
	end
end

return {
	{
		client = true,
		action = "showguis",
		description = "Shows any invisible GUIs",
		run = function(self)
			bind(self, "visibleGuiObjects", true)
		end
	},
	{
		client = true,
		action = "unshowguis",
		description = "Undoes showguis",
		run = function(self)
			unbind(self, "visibleGuiObjects")
		end
	},
	{
		client = true,
		action = "hideguis",
		description = "Hides any GUIs in PlayerGui",
		run = function(self)
			bind(self, "invisibleGuiObjects", false)
		end
	},
	{
		client = true,
		action = "unhideguis",
		description = "Undoes hideguis",
		run = function(self)
			unbind(self, "invisibleGuiObjects")
		end
	}
}