return {
	action = "rejoin|rj",
	description = "Makes you rejoin the game",
	run = function(self)
		-- Alone in the server, it closes as you leave and there is nothing to go back to: join the game again instead (same as IY)
		if #self.players:GetPlayers() <= 1 then
			self.localPlayer:Kick("\nRejoining...")
			task.wait(0.3)
			self.teleportService:Teleport(game.PlaceId, self.localPlayer)
			return
		end

		self.playerService:teleportToJobId(game.JobId)
	end
}
