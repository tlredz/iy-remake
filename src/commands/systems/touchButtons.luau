-- src/commands/systems/touchButtons.luau
-- The round buttons on the screen of a phone or tablet, for the commands that need them (holdButtons, freecam). Each one
-- has an icon, looks like the Roblox jump button, and gets darker while a finger is on it.
--
-- They are always in the same places, so a button is found without looking:
--   bottom right  what is held, under the thumb: up over down, and at their left the boost (action). They take the place of
--                 the jump button, which the commands hide (jumpButton)
--   top right     what is tapped now and then: X (close), and at its left one more (extra). Away from the thumb, so it is
--                 not tapped by mistake

local createService = require("../../framework/services/createService")
local robloxServices = require("../../framework/services/rbxServices")
local frameworkSettings = require("../../framework/settings")
local privateEnv = require("../../framework/environment/private")
local assetsService = require("../../ui/services/assetsService")
local themeService = require("../../ui/services/themeService")
local coreGui = require("../../ui/coreGui")
local tools = require("../../utils/tools")

local UserInputService = robloxServices.UserInputService

local ICON_SIZE = 26
local ARROW_SIZE = 34 -- its image has more empty space around the drawing
local CLOSE_SIZE = 18 -- the image of the X has no empty space around it (see framework/config/ui/icons)
local IDLE_TRANSPARENCY = 0.5
local HELD_TRANSPARENCY = 0.2
local ON_TRANSPARENCY = 0.35
local BLACK = Color3.new(0, 0, 0)

local touchButtons = {}
touchButtons.__index = touchButtons

local SIZE = 60
local GAP = 12
local EDGE = 24 -- space between the buttons and the sides of the screen
local STEP = SIZE + GAP

local BOTTOM, TOP = Vector2.new(1, 1), Vector2.new(1, 0)

-- where each button goes: { anchor, position }
local SLOTS = {
	up = { BOTTOM, UDim2.new(1, -EDGE, 1, -EDGE - STEP) },
	down = { BOTTOM, UDim2.new(1, -EDGE, 1, -EDGE) },
	action = { BOTTOM, UDim2.new(1, -EDGE - STEP, 1, -EDGE) },
	close = { TOP, UDim2.new(1, -EDGE, 0, EDGE) },
	extra = { TOP, UDim2.new(1, -EDGE - STEP, 0, EDGE) },
}

-- the buttons of the last run do nothing anymore, so they are removed when IY runs again
for _, gui in privateEnv.iyTouchGuis or {} do
	gui:Destroy()
end
local openGuis = {}
privateEnv.iyTouchGuis = openGuis

local function isTouch(input): boolean
	return input.UserInputType == Enum.UserInputType.Touch
end

-- A set of buttons, in a ScreenGui of its own: hidden like the one of the window (coreGui, a random name), and over it. self is the command that shows them (its connections are used).
-- holds: the finger that is on each button, by the name of the button. controls: the buttons
function touchButtons.new(command)
	local pad = setmetatable({
		command = command,
		holds = {},
		controls = {},
		labels = {}, -- the text of each button while its icon has no image
		idle = {}, -- the background transparency of each button while no finger is on it
		connections = {},
	}, touchButtons)

	pad.gui = createService.new("ScreenGui", coreGui, {
		Name = tools.randomString(math.random(30, 50)),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = frameworkSettings.ui.displayOrder.touchButtons,
	})
	table.insert(openGuis, pad.gui)

	-- lifting the finger anywhere lets go of the button it was holding
	table.insert(pad.connections, command:connect(UserInputService.InputEnded, function(input)
		for name, touch in pad.holds do
			if touch == input then
				pad:release(name)
			end
		end
	end))

	return pad
end

-- Adds a button. options: slot (a name of SLOTS), icon (a name of ui/themes/icons/interface), and also
--   rotation  degrees the icon is turned
--   iconSize  size of the icon (ICON_SIZE when it is missing)
--   label     the text shown while the icon has no image
--   onTap     runs when the button is tapped. A button without it is only held (see isHeld)
function touchButtons:add(name: string, options): TextButton
	local slot = SLOTS[options.slot]

	local button = createService.new("TextButton", self.gui, {
		Name = name,
		Active = true,
		AnchorPoint = slot[1],
		AutoButtonColor = false,
		BackgroundColor3 = BLACK,
		BackgroundTransparency = IDLE_TRANSPARENCY,
		BorderSizePixel = 0,
		Position = slot[2],
		Size = UDim2.fromOffset(SIZE, SIZE),
		Font = Enum.Font.SourceSansBold,
		Text = "",
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 16,

		createService.new("UICorner", {
			CornerRadius = UDim.new(0.5, 0),
		}),
	})

	local iconSize = options.iconSize or ICON_SIZE
	local icon = createService.new("ImageLabel", button, {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ImageColor3 = Color3.new(1, 1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = options.rotation or 0,
		Size = UDim2.fromOffset(iconSize, iconSize),
	})

	self.controls[name] = button
	self.idle[name] = IDLE_TRANSPARENCY

	table.insert(self.connections, self.command:connect(icon:GetPropertyChangedSignal("Image"), function()
		self:updateLabel(name)
	end))

	if options.icon then
		self:setIcon(name, options.icon, options.label)
	end

	table.insert(self.connections, self.command:connect(button.InputBegan, function(input)
		if isTouch(input) then
			self.holds[name] = input
			button.BackgroundTransparency = HELD_TRANSPARENCY
		end
	end))

	if options.onTap then
		table.insert(self.connections, self.command:connect(button.Activated, options.onTap))
	end

	return button
end

function touchButtons:addUpDown(upName: string, downName: string)
	self:add(upName, { icon = "lucide-arrow-right", rotation = -90, iconSize = ARROW_SIZE, slot = "up" })
	self:add(downName, { icon = "lucide-arrow-right", rotation = 90, iconSize = ARROW_SIZE, slot = "down" })
end

function touchButtons:addClose(onTap: () -> ())
	self:add("close", { icon = "lucide-custom-x", iconSize = CLOSE_SIZE, slot = "close", onTap = onTap })
end

function touchButtons:setIcon(name: string, iconName: string, label: string?)
	self.labels[name] = label
	assetsService:loadImage(self.controls[name].Icon, iconName)
	self:updateLabel(name)
end

-- the text of a button is only there while its icon has no image: an image from a file comes a moment later, or never
function touchButtons:updateLabel(name: string)
	local button = self.controls[name]
	button.Text = if button.Icon.Image == "" then self.labels[name] or "" else ""
end

-- a button that is on has the primary color of the theme
function touchButtons:setOn(name: string, on: boolean)
	local button = self.controls[name]
	self.idle[name] = if on then ON_TRANSPARENCY else IDLE_TRANSPARENCY

	local theme = themeService.selectedTheme
	button.BackgroundColor3 = if on and theme then theme.Colors.Primary else BLACK

	if not self.holds[name] then
		button.BackgroundTransparency = self.idle[name]
	end
end

-- a button that is hidden also lets go of its finger
function touchButtons:setShown(name: string, shown: boolean)
	self.controls[name].Visible = shown

	if not shown then
		self:release(name)
	end
end

function touchButtons:release(name: string)
	self.holds[name] = nil
	self.controls[name].BackgroundTransparency = self.idle[name]
end

function touchButtons:isHeld(name: string): boolean
	return self.holds[name] ~= nil
end

function touchButtons:destroy()
	for _, connection in self.connections do
		connection:Disconnect()
	end

	table.clear(self.connections)
	table.clear(self.holds)
	self.gui:Destroy()
	table.remove(openGuis, table.find(openGuis, self.gui))
end

return touchButtons
