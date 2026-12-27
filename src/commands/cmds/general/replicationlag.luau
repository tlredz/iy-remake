return {
	client = true,
	action = "replicationlag|backtrack",
	description = "Set IncomingReplicationLag",
	args = { kind = "number" },
	run = function(self, args)
		if not self.gameNetworkSettings then
			self:notify("Replication Lag", "this script has no access to the network settings")
			return
		end

		self.gameNetworkSettings.IncomingReplicationLag = args:nextValue()
	end
}