local function setPrompts(self, enabled: boolean)
	-- searched for, since Roblox moves its own interface around between updates
	local prompts = self.coreGui:FindFirstChild("PurchasePromptApp", true)
	if not prompts then
		self:notify("Purchase Prompts", "the purchase prompt of Roblox was not found")
		return
	end

	prompts.Enabled = enabled
end

return {
	{
		client = true,
		action = "noprompts|nopurchaseprompts",
		description = "Prevents the game from showing you purchase/premium prompts",
		run = function(self)
			setPrompts(self, false)
		end
	},
	{
		client = true,
		action = "showprompts|showpurchaseprompts",
		description = "Allows the game to show purchase/premium prompts again",
		run = function(self)
			setPrompts(self, true)
		end
	}
}