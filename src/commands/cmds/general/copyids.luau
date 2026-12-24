local resolvePlayers = require("../../systems/resolvePlayers")

local function collectPlayers(args): { Player }
	return resolvePlayers(args:nextValue())
end

local function formatList(players: { Player }, property: string): string
	local isSingle = #players == 1

	local lines = {}
	for _, player in players do
		local value = (player :: any)[property]
		table.insert(lines, if isSingle then tostring(value) else `@{player.Name}: {value}`)
	end
	return table.concat(lines, "\n")
end

local function joinValues(players: { Player }, property: string): string
	local values = {}
	for _, player in players do
		table.insert(values, tostring((player :: any)[property]))
	end
	return table.concat(values, ", ")
end

local function createIdCommands(config)
	return {
		{
			action = config.notifyAction,
			description = `Notifies a player's {config.label}`,
			args = { kind = "player", optional = true },
			run = function(self, args)
				local players = collectPlayers(args)
				if #players == 0 then return end

				self:notify(config.title, formatList(players, config.property), { copy = true })
			end,
		},
		{
			action = config.copyAction,
			description = `Copies a player's {config.label} to your clipboard`,
			args = { kind = "player", optional = true },
			run = function(self, args)
				local setclipboard = self:expectExploit("setclipboard")
				if setclipboard == nil then return end

				local players = collectPlayers(args)
				if #players == 0 then return end

				setclipboard(joinValues(players, config.property))
				self:notify("Copied ID", `Copied {config.label} to clipboard`)
			end,
		},
	}
end

local userIdCommands = createIdCommands({
	title = "User ID",
	label = "user ID",
	property = "UserId",
	notifyAction = "userid|notifyuserid",
	copyAction = "copyuserid|copyid",
})

local appearanceIdCommands = createIdCommands({
	title = "Appearance ID",
	label = "character appearance ID",
	property = "CharacterAppearanceId",
	notifyAction = "appearanceid|aid",
	copyAction = "copyappearanceid|caid",
})

local copyCreatorId = {
	action = "copycreatorid|copycreator",
	description = "Copies the game creator's user ID to your clipboard",
	run = function(self)
		local setclipboard = self:expectExploit("setclipboard")
		if setclipboard == nil then return end

		local creatorId = game.CreatorId
		if game.CreatorType == Enum.CreatorType.Group then
			local owner = self.groupService:GetGroupInfoAsync(creatorId).Owner
			if not owner then
				self:notify("Copied ID", "the group of this game has no owner")
				return
			end

			creatorId = owner.Id
		elseif game.CreatorType ~= Enum.CreatorType.User then
			return
		end

		setclipboard(tostring(creatorId))
		self:notify("Copied ID", "Copied creator ID to clipboard")
	end,
}

return {
	userIdCommands[1],
	userIdCommands[2],
	appearanceIdCommands[1],
	appearanceIdCommands[2],
	copyCreatorId,
}