local function enablePrompts(self): boolean
	local garbage = self:collectGarbage("disabledPrompts")
	if not garbage then return false end

	garbage.connection:Disconnect()

	for prompt in garbage.prompts do
		if prompt.Parent then
			prompt.Enabled = true
		end
	end

	return true
end

local function disablePrompts(self)
	-- only the prompts that were enabled are kept, so enablepp does not turn on one that the game keeps off
	local garbage = self:createGarbage("disabledPrompts")
	garbage.prompts = {}

	local function disable(object: Instance)
		if object:IsA("ProximityPrompt") and object.Enabled then
			object.Enabled = false
			garbage.prompts[object] = true
		end
	end

	garbage.connection = self:connect(workspace.DescendantAdded, disable)

	for _, object in workspace:GetDescendants() do
		disable(object)
	end
end

local function createLimitCommand(action: string, description: string, className: string)
	return {
		action = action,
		description = description,
		run = function()
			for _, object in workspace:GetDescendants() do
				if object:IsA(className) then
					object.MaxActivationDistance = math.huge
				end
			end
		end
	}
end

return {
	createLimitCommand(
		"noclickdetectorlimits|nocdlimits|removecdlimits",
		"Removes the activation distance limit of ClickDetectors",
		"ClickDetector"
	),
	createLimitCommand(
		"noproximitypromptlimits|nopplimits|removepplimits",
		"Removes the activation distance limit of ProximityPrompts",
		"ProximityPrompt"
	),
	{
		action = "instantproximityprompts|instantpp",
		description = "Fires proximity prompts as soon as they are held (needs fireproximityprompt)",
		run = function(self)
			local fireproximityprompt = self.executorEnv.fireproximityprompt
			
			if not fireproximityprompt then
				self:notify("Incompatible Exploit", "Your exploit does not support this command (missing fireproximityprompt)")
				return
			end
			
			if self:isRunning("instantpp") then
				self:notify("instant proximity prompts is already enabled")
				return
			end
			
			self:collectGarbage("instantpp")
			
			local garbage = self:createGarbage("instantpp")
			garbage.connection = self:connect(self.proximityPromptService.PromptButtonHoldBegan, function(prompt)
				fireproximityprompt(prompt)
			end)
		end
	},
	{
		action = "uninstantproximityprompts|uninstantpp",
		description = "Disables instant proximity prompts",
		run = function(self)
			local garbage = self:collectGarbage("instantpp")
			if garbage and garbage.connection then
				garbage.connection:Disconnect()
			end
		end
	},
	{
		client = true,
		action = "disableproximityprompts|disablepp",
		description = "Disables all proximity prompts, including new ones",
		run = function(self)
			enablePrompts(self)
			disablePrompts(self)
			self:notify("Proximity Prompts", "disabled")
		end
	},
	{
		client = true,
		action = "enableproximityprompts|enablepp",
		description = "Undoes disableproximityprompts",
		run = function(self)
			if enablePrompts(self) then
				self:notify("Proximity Prompts", "enabled")
			end
		end
	}
}
