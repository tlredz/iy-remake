local resolvePlayers = require("../../systems/resolvePlayers")

return {
	{
		client = true,
		action = "muteboombox",
		description = "Mutes someones boombox",
		args = {
			kind = "player"
		},
		run = function(self, args)
			-- the sounds that were playing, for unmuteboombox
			local muted = self:registerGarbage("mutedBoombox")
			
			for _, player in resolvePlayers(args:nextValue()) do
				for _, container in { player.Character, player:FindFirstChildOfClass("Backpack") } do
					for _, sound in container:GetDescendants() do
						if sound:IsA("Sound") and sound.Playing then
							sound.Playing = false
							muted[sound] = player
						end
					end
				end
			end
		end
	},
	{
		client = true,
		action = "unmuteboombox",
		description = "Unmutes someones boombox",
		args = {
			kind = "player"
		},
		run = function(self, args)
			-- only the sounds that were muted: a character also has the sounds of its steps, jumps and falls
			local muted = self:registerGarbage("mutedBoombox")
			
			for _, player in resolvePlayers(args:nextValue()) do
				for sound, owner in muted do
					if owner == player then
						muted[sound] = nil
						sound.Playing = true
					end
				end
			end
		end
	}
}
