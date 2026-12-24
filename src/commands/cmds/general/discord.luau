return {
	action = "discord|support|help",
	description = "Invite to the Infinite Yield discord server.",
	run = function(self)
		local link = self.config.links.discord
		local setclipboard = self.executorEnv.setclipboard

		if setclipboard then
			setclipboard(link)
			self:notify("Discord Invite", `copied to your clipboard\n{link}`)
		else
			self:notify("Discord Invite", link)
		end
	end
}
