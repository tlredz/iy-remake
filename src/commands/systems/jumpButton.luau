-- src/commands/systems/jumpButton.luau
-- Hides the Roblox jump button of a phone while a command makes jumping useless (flying, freecam), so its place is free
-- for the buttons of the command. Several commands can hide it at once: it comes back when the last one lets it go.

local localPlayer = require("../../framework/services/localPlayer")
local privateEnv = require("../../framework/environment/private")

local jumpButton = {}

local owners = {}
local button = nil
local connection = nil
local wasVisible = false -- what Roblox wants for it

local function find(): GuiObject?
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
	return touchGui and touchGui:FindFirstChild("JumpButton", true)
end

function jumpButton.hide(owner: string)
	owners[owner] = true

	-- Roblox can make a new one, so a button that is gone is looked for again
	if button and button.Parent ~= nil then return end

	if connection then
		connection:Disconnect()
		connection = nil
	end

	button = find()
	if not button then return end

	wasVisible = button.Visible
	button.Visible = false

	-- it shows again on its own (Roblox turns the controls on), and is hidden again
	connection = button:GetPropertyChangedSignal("Visible"):Connect(function()
		if button.Visible then
			wasVisible = true
			button.Visible = false
		end
	end)
end

local function giveBack()
	if not button then return end

	connection:Disconnect()
	connection = nil

	button.Visible = wasVisible
	button = nil
end

function jumpButton.release(owner: string)
	owners[owner] = nil

	if next(owners) == nil then
		giveBack()
	end
end

-- when IY runs again, the last run gives the button back: nothing else would show it
if privateEnv.iyGiveJumpButtonBack then
	privateEnv.iyGiveJumpButtonBack()
end
privateEnv.iyGiveJumpButtonBack = giveBack

return jumpButton
