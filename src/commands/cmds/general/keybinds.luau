-- clickdelete and clickteleport: while one is on, clicking (computer) or tapping (phone) the world does its action.
-- Running the command again turns it off. Only one of them is on at a time, since both use the same click.

local worldTap = require("../../systems/worldTap")

local DELETE = "clickdelete"
local TELEPORT = "clickteleport"
local MAX_UNDO = 100

local function stop(self, name: string): boolean
	local garbage = self:collectGarbage(name)
	if not garbage then return false end

	for _, connection in garbage.connections do
		connection:Disconnect()
	end
	return true
end

local function start(self, name: string, onTap: () -> ())
	stop(self, DELETE)
	stop(self, TELEPORT)

	local garbage = self:createGarbage(name)
	garbage.connections = worldTap.connect(self, onTap)
end

-- The deleted parts, the last one at the end, for undodelete
local function getDeleted(self)
	local garbage = self:registerGarbage("clickdeleted")
	garbage.list = garbage.list or {}
	return garbage.list
end

local function deleteTarget(self)
	local target = self.playerService:getMouse().Target
	local character = self.playerService:getCharacter()

	if not target or target:IsA("Terrain") then return end
	if character and target:IsDescendantOf(character) then return end

	local deleted = getDeleted(self)
	table.insert(deleted, { part = target, parent = target.Parent })
	if #deleted > MAX_UNDO then
		table.remove(deleted, 1)
	end

	target.Parent = nil
end

return {
	{
		client = true,
		action = "clickdelete",
		description = "Click or tap parts to delete them (CLIENT). Run it again to turn it off",
		run = function(self)
			if self:isRunning(DELETE) then
				self:run("unclickdelete")
				return
			end

			start(self, DELETE, function()
				deleteTarget(self)
			end)
			self:notify("Click Delete", `on: {if self.isMobile then "tap" else "click"} a part to delete it. Use 'undodelete' to bring the last one back`)
		end
	},
	{
		client = true,
		action = "unclickdelete|noclickdelete",
		description = "Turns off clickdelete",
		run = function(self)
			if stop(self, DELETE) then
				self:notify("Click Delete", "off")
			end
		end
	},
	{
		client = true,
		action = "undodelete",
		description = "Brings back the last part removed by clickdelete",
		run = function(self)
			local last = table.remove(getDeleted(self))

			if not last then
				self:notify("Click Delete", "there is nothing to bring back")
				return
			end

			local restored = pcall(function()
				last.part.Parent = last.parent
			end)
			if not restored then
				self:notify("Click Delete", "that part cannot be brought back")
			end
		end
	},
	{
		action = "clickteleport|clicktp",
		description = "Click or tap a spot to teleport there. Run it again to turn it off",
		run = function(self)
			if self:isRunning(TELEPORT) then
				self:run("unclickteleport")
				return
			end

			-- the function of the command, and not self:run: a tap is not a command the player used
			local teleport = self:getCommandData("mouseteleport").run

			start(self, TELEPORT, function()
				teleport(self)
			end)
			self:notify("Click Teleport", `on: {if self.isMobile then "tap" else "click"} a spot to teleport there`)
		end
	},
	{
		action = "unclickteleport|unclicktp|noclicktp",
		description = "Turns off clickteleport",
		run = function(self)
			if stop(self, TELEPORT) then
				self:notify("Click Teleport", "off")
			end
		end
	}
}
