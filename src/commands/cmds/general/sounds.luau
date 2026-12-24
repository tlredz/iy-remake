-- Sound commands. They only touch the sounds of the game, not the ones of the Roblox interface (CoreGui).

local NOTIFY_TITLE = "Sounds"

local function isGameSound(self, object: Instance): boolean
	return object:IsA("Sound") and not object:IsDescendantOf(self.coreGui)
end

local function destroySounds(self)
	for _, object in game:GetDescendants() do
		if isGameSound(self, object) then
			object:Destroy()
		end
	end
end

local function stopKillLoop(self): boolean
	local garbage = self:collectGarbage("loopkillsounds")
	if not garbage then return false end

	garbage.connection:Disconnect()
	return true
end

return {
	{
		client = true,
		action = "pausesounds|stopsounds",
		description = "Pauses every sound that is playing (playsounds resumes them)",
		run = function(self)
			-- kept between runs, so pausing twice does not forget the sounds of the first time
			local garbage = self:registerGarbage("pausedSounds")
			local count = 0

			for _, object in game:GetDescendants() do
				if isGameSound(self, object) and object.IsPlaying then
					object:Pause()
					garbage[object] = true
					count += 1
				end
			end

			self:notify(NOTIFY_TITLE, `paused {count} sound(s)`)
		end
	},
	{
		client = true,
		action = "playsounds|resumesounds",
		description = "Resumes the sounds paused by pausesounds",
		run = function(self)
			local garbage = self:collectGarbage("pausedSounds")
			local count = 0

			for sound in garbage or {} do
				if sound.Parent then
					sound:Resume()
					count += 1
				end
			end

			self:notify(NOTIFY_TITLE, if count > 0 then `resumed {count} sound(s)` else "there are no paused sounds")
		end
	},
	{
		client = true,
		action = "killsounds|destroysounds|nosounds",
		description = "Deletes every sound of the game (cannot be undone)",
		run = function(self)
			destroySounds(self)
		end
	},
	{
		client = true,
		action = "loopkillsounds|lksounds",
		description = "Deletes every sound of the game, including new ones",
		run = function(self)
			stopKillLoop(self)

			local garbage = self:createGarbage("loopkillsounds")
			garbage.connection = self:connect(game.DescendantAdded, function(object)
				if isGameSound(self, object) then
					-- deferred: an object cannot be destroyed while it is still being parented
					task.defer(object.Destroy, object)
				end
			end)

			destroySounds(self)
			self:notify(NOTIFY_TITLE, "deleting every sound")
		end
	},
	{
		client = true,
		action = "unloopkillsounds|unlksounds",
		description = "Disables loopkillsounds",
		run = function(self)
			if stopKillLoop(self) then
				self:notify(NOTIFY_TITLE, "new sounds are not deleted anymore")
			end
		end
	}
}
