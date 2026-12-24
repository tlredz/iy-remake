return {
	action = "notifyping|ping",
	description = "Notify yourself your ping",
	run = function(self)
		local ping = math.round(self.localPlayer:GetNetworkPing() * 1000)
		self:notify("Ping", `{ping}ms`)
	end
}