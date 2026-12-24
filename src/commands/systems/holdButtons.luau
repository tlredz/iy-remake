-- /src/commands/systems/holdButtons.luau

-- The UP and DOWN buttons of the commands that go up and down with keys (fly, vehiclefly and float), for phones and
-- tablets. They sit at the right edge, above the jump button. Several commands can use them at the same time: they show
-- while at least one does. On a computer nothing is created, and isHeld is always false.

local createService = require("../../framework/services/createService")
local robloxServices = require("../../framework/services/rbxServices")
local isMobile = require("../../framework/environment/isMobile")
local coreGui = require("../../ui/coreGui")
local tools = require("../../utils/tools")

local UserInputService = robloxServices.UserInputService

local BUTTON_SIZE = 56
local BUTTON_GAP = 10
local EDGE_OFFSET = 24
local GUI_NAME = tools.randomString(math.random(30, 50))

local holdButtons = {}

local owners = {}
local holds = {}
local connections = {}
local gui = nil

local function createButton(self, name: string, text: string, offsetY: number)
	local button = createService.new("TextButton", gui, {
		Name = name,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -EDGE_OFFSET, 0.4, offsetY),
		Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 16,
		Active = true,
	})

	table.insert(connections, self:connect(button.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			holds[name] = input
		end
	end))
end

local function createGui(self)
	gui = createService.new("ScreenGui", coreGui, {
		Name = GUI_NAME,
		ResetOnSpawn = false,
		DisplayOrder = 50,
	})

	local offset = (BUTTON_SIZE + BUTTON_GAP) / 2
	createButton(self, "up", "UP", -offset)
	createButton(self, "down", "DOWN", offset)

	-- lifting the finger anywhere lets go of the button it was holding
	table.insert(connections, self:connect(UserInputService.InputEnded, function(input)
		for name, touch in holds do
			if touch == input then
				holds[name] = nil
			end
		end
	end))
end

-- Shows the buttons for a command. `owner` is the name used to release them
function holdButtons.show(self, owner: string)
	if not isMobile then return end

	owners[owner] = true
	if not gui then
		createGui(self)
	end
end

-- Hides the buttons, once no command needs them
function holdButtons.hide(owner: string)
	owners[owner] = nil
	if not gui or next(owners) ~= nil then return end

	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(holds)

	gui:Destroy()
	gui = nil
end

-- name: "up" or "down"
function holdButtons.isHeld(name: string): boolean
	return holds[name] ~= nil
end

return holdButtons
