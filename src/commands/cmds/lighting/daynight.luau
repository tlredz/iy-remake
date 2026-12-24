local function stopCycle(self): boolean
	local garbage = self:collectGarbage("dayNightCycle")
	if not garbage then return false end

	pcall(task.cancel, garbage.thread)
	return true
end

return {
	{
		client = true,
		action = "time|clocktime",
		description = "Sets the time of day for the client (0 to 24)",
		args = { kind = "number", name = "hour", clamp = {0, 24} },
		run = function(self, args)
			self.robloxServices.Lighting.ClockTime = args:nextValue()
		end
	},
	{
		client = true,
		action = "day",
		description = "Changes the time to day for the client",
		run = function(self)
			self.robloxServices.Lighting.ClockTime = 14
		end
	},
	{
		client = true,
		action = "night",
		description = "Changes the time to night for the client",
		run = function(self)
			self.robloxServices.Lighting.ClockTime = 0
		end
	},
	{
		client = true,
		action = "daynightcycle|dncycle",
		description = "Starts a day and night cycle for the client",
		args = {
			{ kind = "number", name = "hours per step", optional = true, clamp = {0, 24} },
			{ kind = "number", name = "delay", optional = true, min = 0 }
		},
		run = function(self, args)
			stopCycle(self)

			local lighting = self.robloxServices.Lighting
			local step = args:nextValue() or 0.05
			local delay = args:nextValue() or 0.05

			local garbage = self:createGarbage("dayNightCycle")
			garbage.thread = task.spawn(function()
				while true do
					lighting.ClockTime = (lighting.ClockTime + step) % 24
					task.wait(delay)
				end
			end)
		end
	},
	{
		client = true,
		action = "undaynightcycle|undncycle|stopdncycle",
		description = "Stops the day and night cycle",
		run = function(self)
			stopCycle(self)
		end
	}
}
