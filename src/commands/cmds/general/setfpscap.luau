local UNLIMITED_FPS = 1000

return {
	{
		client = true,
		action = "setfpscap|fpscap|maxfps",
		description = "limits your FPS",
		args = {
			kind = "number",
			min = 1,
			max = 10000
		},
		run = function(self, args)
			local cap = args:nextValue()
			self.executorEnv.setfpscap(cap)
		end
	},
	{
		client = true,
		action = "removefpscap|unfpscap",
		description = "Removes the FPS limit",
		run = function(self)
			self.executorEnv.setfpscap(UNLIMITED_FPS)
		end
	}
}
