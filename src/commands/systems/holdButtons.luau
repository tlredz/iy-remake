-- /src/commands/systems/holdButtons.luau

-- The buttons of the commands that fly (fly, vehiclefly, cframefly and float), for phones and tablets (touchButtons):
--   up, down  held to go up and down
--   boost     held to go faster, for the commands that have a speed (float has none)
--   toggle    turns the flight off and on again. It stays with the X while the flight is off
--   X         the command stops and its buttons go away, the same as its 'un' command
-- The held ones show only while something flies, and the jump button is hidden meanwhile.
--
-- When several commands are used at the same time, X and the toggle are for the last one, and the ones before it come
-- back when it is closed. On a computer nothing is created, and isHeld is always false.

local isMobile = require("../../framework/environment/isMobile")
local touchButtons = require("./touchButtons")
local jumpButton = require("./jumpButton")

local JUMP_OWNER = "flight"
local BOOST = 2 -- how many times faster it goes while boost is held

local holdButtons = {}

local owners = {} -- the commands that show the buttons, the last one at the end: { name, controls, active }
local pad = nil
local covered = false

local function find(owner: string): number?
	for index, entry in owners do
		if entry.name == owner then
			return index
		end
	end

	return nil
end

local function refresh()
	local current = owners[#owners]
	if not (pad and current) then return end

	local flying, boosts = false, false
	for _, entry in owners do
		if entry.active then
			flying = true
			boosts = boosts or entry.controls.boost == true
		end
	end

	pad:setIcon("toggle", current.controls.icon, current.controls.label)
	pad:setOn("toggle", current.active)
	pad:setShown("up", flying)
	pad:setShown("down", flying)
	pad:setShown("boost", boosts)

	if flying then
		jumpButton.hide(JUMP_OWNER)
	else
		jumpButton.release(JUMP_OWNER)
	end
end

local function createPad(self)
	pad = touchButtons.new(self)

	pad.gui.Enabled = not covered

	pad:addUpDown("up", "down")
	pad:addClose(function()
		owners[#owners].controls.close()
	end)

	pad:add("boost", { icon = "lucide-zap", slot = "action" })

	pad:add("toggle", {
		slot = "extra",
		onTap = function()
			local current = owners[#owners]

			if current.active then
				current.controls.pause()
			else
				current.controls.start()
			end
		end,
	})
end

-- Shows the buttons for a command that started. `owner` is the name used to release them. controls:
--   icon, label  what the toggle shows (label: the text while the icon has no image)
--   boost        true when the command goes faster with getBoost
--   start        starts it again, after a pause
--   pause        stops it, and keeps the buttons (it calls setActive)
--   close        stops it, and releases the buttons (it calls hide)
function holdButtons.show(self, owner: string, controls)
	if not isMobile then return end

	local index = find(owner)
	if index then
		table.remove(owners, index)
	end
	table.insert(owners, { name = owner, controls = controls, active = true })

	if not pad then
		createPad(self)
	end
	refresh()
end

-- Tells whether a command that has the buttons is flying now. It does nothing for one that has not
function holdButtons.setActive(owner: string, active: boolean)
	local index = find(owner)
	if not index then return end

	owners[index].active = active
	refresh()
end

-- Releases the buttons. They go away once no command needs them
function holdButtons.hide(owner: string)
	local index = find(owner)
	if not index then return end

	table.remove(owners, index)

	if #owners > 0 then
		refresh()
		return
	end

	jumpButton.release(JUMP_OWNER)
	pad:destroy()
	pad = nil
end

-- Freecam has its own buttons in the same places, so these wait while it is on (the character does not move then)
function holdButtons.setCovered(value: boolean)
	covered = value
	if not pad then return end

	pad.gui.Enabled = not covered
	if covered then
		pad:release("up")
		pad:release("down")
		pad:release("boost")
	end
end

-- name: "up", "down" or "boost"
function holdButtons.isHeld(name: string): boolean
	return pad ~= nil and pad:isHeld(name)
end

-- what the speed of a flight is multiplied by: more than 1 while the boost button is held
function holdButtons.getBoost(): number
	return if holdButtons.isHeld("boost") then BOOST else 1
end

return holdButtons
