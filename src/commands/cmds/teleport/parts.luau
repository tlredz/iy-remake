-- Moves the character to a CFrame, either instantly or with a tween.
-- Un-seats the character and waits a little first, like the original IY.
-- A tween is waited for, so each part is reached before going to the next one.
-- Returns false when the trip was cancelled (canceltp, or another teleport).
local function travelTo(self, targetCFrame: CFrame, tween: boolean): boolean
	self.playerService:unseat()
	task.wait(self.privateEnv.gotopartDelay or 0.1)

	if tween then
		local trip = self.playerService:tweenTeleportTo({
			target = targetCFrame,
			speed = self.privateEnv.tweenSpeed
		})
		return trip ~= nil and trip.Completed:Wait() == Enum.PlaybackState.Completed
	end

	return self.playerService:setRootCFrame(targetCFrame)
end

-- config: action, description, kind, argName, className, field ("Name" or "ClassName"), cframeOf, tween
local function createGotoCommand(config)
	return {
		action = config.action,
		description = config.description,
		args = { kind = config.kind, name = config.argName },
		run = function(self, args)
			local query = (args:nextValue() or ""):lower()
			local found = false
			
			for _, object in workspace:GetDescendants() do
				if object:IsA(config.className) and object[config.field]:lower() == query then
					found = true
					if not travelTo(self, config.cframeOf(object), config.tween) then return end
				end
			end
			
			if not found then
				self:notify("Goto", `nothing named '{query}' was found`)
			end
		end
	}
end

-- config: action, description, kind, argName, className, field
local function createBringCommand(config)
	return {
		action = config.action,
		description = config.description,
		args = { kind = config.kind, name = config.argName },
		run = function(self, args)
			local query = (args:nextValue() or ""):lower()
			local root = self.playerService:getRootPart()
			if not root then return end
			
			for _, object in workspace:GetDescendants() do
				if object:IsA(config.className) and object[config.field]:lower() == query then
					object.CFrame = root.CFrame
				end
			end
		end
	}
end

local function partCFrame(object)
	return object.CFrame
end

local function modelCFrame(object)
	return object:GetPivot()
end

return {
	createGotoCommand({
		action = "gotopart|topart",
		description = "Teleports you to every part with the given name",
		kind = "string", argName = "part name",
		className = "BasePart", field = "Name", cframeOf = partCFrame, tween = false
	}),
	createGotoCommand({
		action = "tweengotopart|tgotopart|ttopart",
		description = "Tweens you to every part with the given name",
		kind = "string", argName = "part name",
		className = "BasePart", field = "Name", cframeOf = partCFrame, tween = true
	}),
	createGotoCommand({
		action = "gotopartclass|gpc",
		description = "Teleports you to every part with the given class name",
		kind = "className", argName = "class name",
		className = "BasePart", field = "ClassName", cframeOf = partCFrame, tween = false
	}),
	createGotoCommand({
		action = "tweengotopartclass|tgpc",
		description = "Tweens you to every part with the given class name",
		kind = "className", argName = "class name",
		className = "BasePart", field = "ClassName", cframeOf = partCFrame, tween = true
	}),
	createGotoCommand({
		action = "gotomodel|tomodel",
		description = "Teleports you to every model with the given name",
		kind = "string", argName = "model name",
		className = "Model", field = "Name", cframeOf = modelCFrame, tween = false
	}),
	createGotoCommand({
		action = "tweengotomodel|tgotomodel|ttomodel",
		description = "Tweens you to every model with the given name",
		kind = "string", argName = "model name",
		className = "Model", field = "Name", cframeOf = modelCFrame, tween = true
	}),
	createBringCommand({
		action = "bringpart",
		description = "Brings every part with the given name to you",
		kind = "string", argName = "part name",
		className = "BasePart", field = "Name"
	}),
	createBringCommand({
		action = "bringpartclass|bpc",
		description = "Brings every part with the given class name to you",
		kind = "className", argName = "class name",
		className = "BasePart", field = "ClassName"
	}),
	{
		action = "gotopartdelay",
		description = "Sets the delay before the goto part commands teleport (default is 0.1)",
		args = { kind = "number", name = "delay", optional = true },
		run = function(self, args)
			self.privateEnv.gotopartDelay = args:nextValue() or 0.1
		end
	}
}
