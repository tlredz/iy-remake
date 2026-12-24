-- The creator of the game. For a group game that is the owner of the group, or nil when the group has no owner.
local function getOwnerId(self)
	local creatorId = game.CreatorId

	if game.CreatorType ~= Enum.CreatorType.User then
		local owner = self.groupService:GetGroupInfoAsync(creatorId).Owner
		if not owner then return nil end

		creatorId = owner.Id
	end

	return creatorId
end

return {
	{
		action = "creatorid",
		description = "Notifies the creator's ID. Its copy button copies the ID",
		run = function(self)
			local ownerId = getOwnerId(self)
			if not ownerId then
				self:notify("Creator Id", "the group of this game has no owner")
				return
			end

			ownerId = tostring(ownerId)
			self:notify("Creator Id", `the OwnerId is '{ownerId}'`, nil, { copy = true, copyText = ownerId })
		end
	},
	{
		client = true,
		action = "setcreatorid|setascreator",
		description = "Sets your userid to the creators ID",
		run = function(self, args)
			local ownerId = getOwnerId(self)
			if not ownerId then
				self:notify("Set ID", "the group of this game has no owner")
				return
			end

			self.localPlayer.UserId = ownerId
			self:notify("Set ID", `Set UserId to '{ownerId}'`)
		end
	}
}
