local DANCES_R6 = {
	"27789359", "30196114", "248263260", "45834924", "33796059", "28488254", "52155728"
}

local DANCES_R15 = {
	"3333432454", "4555808220", "4049037604", "4555782893", "10214311282",
	"10714010337", "10713981723", "10714372526", "10714076981", "10714392151", "11444443576"
}

local function stopTracks(humanoid: Humanoid)
	for _, track in humanoid:GetPlayingAnimationTracks() do
		track:Stop()
	end
end

local function setAnimateDisabled(self, disabled: boolean)
	local character = self.localPlayer.Character
	local animate = character and character:FindFirstChild("Animate")
	if animate then
		animate.Disabled = disabled
	end
end

local function refreshAnimations(self)
	local humanoid = self.playerService:getHumanoid()
	local character = self.localPlayer.Character
	local animate = character and character:FindFirstChild("Animate")
	
	if not (humanoid and animate) then
		self:notify("Refresh Animations", "Failed to get Animate/Humanoid")
		return
	end
	
	animate.Disabled = true
	stopTracks(humanoid)
	animate.Disabled = false
end

local function stopDance(self)
	local garbage = self:collectGarbage("dance")
	if garbage and garbage.track then
		garbage.track:Stop()
		garbage.track:Destroy()
	end
end

local function setCustomAnimations(self, allowed: boolean)
	local starterPlayer = self.robloxServices.StarterPlayer
	local success = pcall(function()
		starterPlayer.AllowCustomAnimations = allowed
	end)
	
	-- some executors cannot write it directly
	if not success then
		local sethiddenproperty = self:expectExploit("sethiddenproperty")
		if not sethiddenproperty then return end
		
		sethiddenproperty(starterPlayer, "AllowCustomAnimations", allowed)
	end
	
	refreshAnimations(self)
end

return {
	{
		action = "animation|anim",
		description = "Plays an animation by its asset ID (overlay plays it over your other animations)",
		args = {
			{ kind = "string", name = "animation id" },
			{ kind = "number", name = "speed", optional = true },
			{ kind = "boolean", name = "overlay", optional = true }
		},
		run = function(self, args)
			local humanoid = self.playerService:getHumanoid()
			if not humanoid then return end
			
			local id = tostring(args:nextValue())
			local speed = args:nextValue()
			local overlay = args:nextValue()
			if not id:find("rbxassetid://") then
				id = "rbxassetid://" .. id
			end
			
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			
			local track = humanoid:LoadAnimation(animation)
			track.Priority = if overlay then Enum.AnimationPriority.Action else Enum.AnimationPriority.Movement
			track:Play()
			
			if speed then
				track:AdjustSpeed(speed)
			end
		end
	},
	{
		action = "emote|em",
		description = "Plays an emote by its animation ID (optional speed)",
		args = {
			{ kind = "number", name = "emote id" },
			{ kind = "number", name = "speed", optional = true }
		},
		run = function(self, args)
			local humanoid = self.playerService:getHumanoid()
			if not humanoid then return end

			local emoteId = args:nextValue()
			local played, track = pcall(function()
				return humanoid:PlayEmoteAndGetAnimTrackById(emoteId)
			end)

			-- an ID that is not an emote gives no track (or an error), so the person is told instead of nothing happening
			if not played or not track then
				self:notify("Emote", `there is no emote with the ID {emoteId}`)
				return
			end

			local speed = args:nextValue()
			if track and speed then
				track:AdjustSpeed(speed)
			end
		end
	},
	{
		action = "defemote",
		description = "Plays one of the default Roblox emotes",
		args = {
			kind = "string",
			name = "emote",
			options = "wave|point|cheer|laugh|dance|dance2|dance3"
		},
		run = function(self, args)
			local character = self.localPlayer.Character
			local animate = character and character:FindFirstChild("Animate")
			local playEmote = animate and animate:FindFirstChild("PlayEmote")

			if not playEmote then
				self:notify("Emote", "this game does not use the default Roblox animations")
				return
			end

			local success, played = pcall(playEmote.Invoke, playEmote, args:nextValue())
			if not (success and played) then
				self:notify("Emote", "could not play it. Stand still and try again")
			end
		end
	},
	{
		action = "noanim",
		description = "Disables the default Roblox animations",
		run = function(self)
			setAnimateDisabled(self, true)
		end
	},
	{
		action = "reanim",
		description = "Enables the default Roblox animations again",
		run = function(self)
			setAnimateDisabled(self, false)
		end
	},
	{
		action = "animspeed",
		description = "Sets the speed of every playing animation (default is 1)",
		args = { kind = "number", name = "speed", optional = true },
		run = function(self, args)
			local humanoid = self.playerService:getHumanoid()
			if not humanoid then return end
			
			local speed = args:nextValue() or 1
			for _, track in humanoid:GetPlayingAnimationTracks() do
				track:AdjustSpeed(speed)
			end
		end
	},
	{
		action = "stopanimations|stopanims|stopanim",
		description = "Stops every playing animation",
		run = function(self)
			local humanoid = self.playerService:getHumanoid()
			if humanoid then
				stopTracks(humanoid)
			end
		end
	},
	{
		action = "refreshanimations|refreshanimation|refreshanims|refreshanim",
		description = "Restarts your character's default animations",
		run = function(self)
			refreshAnimations(self)
		end
	},
	{
		action = "allowcustomanim|allowcustomanimations",
		description = "Allows custom animations on your character",
		run = function(self)
			setCustomAnimations(self, true)
		end
	},
	{
		action = "unallowcustomanim|unallowcustomanimations",
		description = "Stops custom animations on your character",
		run = function(self)
			setCustomAnimations(self, false)
		end
	},
	{
		action = "loopanimation|loopanim",
		description = "Makes the animations that are currently playing loop",
		run = function(self)
			local humanoid = self.playerService:getHumanoid()
			if not humanoid then return end
			
			for _, track in humanoid:GetPlayingAnimationTracks() do
				track.Looped = true
			end
		end
	},
	{
		action = "dance",
		description = "Plays a random dance on a loop",
		run = function(self)
			local humanoid = self.playerService:getHumanoid()
			if not humanoid then return end
			
			stopDance(self)
			
			local ids = humanoid.RigType == Enum.HumanoidRigType.R15 and DANCES_R15 or DANCES_R6
			local animation = Instance.new("Animation")
			animation.AnimationId = "rbxassetid://" .. ids[math.random(1, #ids)]
			
			local track = humanoid:LoadAnimation(animation)
			track.Looped = true
			track:Play()
			
			self:registerGarbage("dance").track = track
		end
	},
	{
		action = "undance|nodance",
		description = "Stops the dance",
		run = function(self)
			stopDance(self)
		end
	}
}
