-- autoclick and autokeypress send input through VirtualInputManager over and over.
-- The delays are in seconds: the press lasts for the release delay, then waits the click delay.
-- They wait while you type in a text box (the command bar or the chat), so the command that turns them off can be written.
-- With a keyboard, Backspace and = together turn them off too (same as IY).

local MIN_WAIT = 0.01

local function wait(seconds: number)
	task.wait(math.max(seconds, MIN_WAIT))
end

local function stopLoop(self, name: string): boolean
	local garbage = self:collectGarbage(name)
	if not garbage then return false end

	garbage.running = false
	if garbage.connection then
		garbage.connection:Disconnect()
	end
	return true
end

local function isKey(input: InputObject, key: Enum.KeyCode, held: Enum.KeyCode, userInput): boolean
	return input.KeyCode == key and userInput:IsKeyDown(held)
end

-- press(true) starts the input, press(false) ends it
local function startLoop(self, name: string, clickDelay: number, releaseDelay: number, press: (boolean) -> ())
	stopLoop(self, name)

	local garbage = self:createGarbage(name)
	garbage.running = true

	local userInput = self.robloxServices.UserInputService
	local BACKSPACE, EQUALS = Enum.KeyCode.Backspace, Enum.KeyCode.Equals

	garbage.connection = self:connect(userInput.InputBegan, function(input)
		if isKey(input, BACKSPACE, EQUALS, userInput) or isKey(input, EQUALS, BACKSPACE, userInput) then
			stopLoop(self, name)
			self:notify(name, "stopped")
		end
	end)

	task.spawn(function()
		while garbage.running do
			if userInput:GetFocusedTextBox() then
				wait(clickDelay)
				continue
			end

			press(true)
			wait(releaseDelay)
			press(false)
			wait(clickDelay)
		end
	end)

	self:notify(name, if self.isMobile then `on, use 'un{name}' to stop` else `on, press Backspace and = together to stop (or use 'un{name}')`)
end

return {
	{
		action = "autoclick",
		description = "Automatically clicks where your mouse is (on a phone, where you last tapped)",
		args = {
			{
				kind = "number",
				name = "click delay",
				optional = true
			},
			{
				kind = "number",
				name = "release delay",
				optional = true
			}
		},
		run = function(self, args)
			local clickDelay = args:nextValue() or 0.1
			local releaseDelay = args:nextValue() or 0.05

			local virtualInput = self.robloxServices.VirtualInputManager
			startLoop(self, "autoclick", clickDelay, releaseDelay, function(down: boolean)
				-- the mouse does not count the top bar of the screen, and the event does
				local mouse = self.playerService:getMouse()
				local inset = self.guiService:GetGuiInset()
				virtualInput:SendMouseButtonEvent(mouse.X + inset.X, mouse.Y + inset.Y, 0, down, game, 0)
			end)
		end
	},
	{
		action = "unautoclick|noautoclick",
		description = "Turns off autoclick",
		run = function(self)
			stopLoop(self, "autoclick")
		end
	},
	{
		action = "autokeypress|keypress",
		description = "Automatically presses a key with a set delay",
		args = {
			{
				kind = "keycode"
			},
			{
				kind = "number",
				name = "click delay",
				optional = true
			},
			{
				kind = "number",
				name = "release delay",
				optional = true
			}
		},
		run = function(self, args)
			local keyCode = args:nextValue()
			local clickDelay = args:nextValue() or 0.1
			local releaseDelay = args:nextValue() or 0.05

			local virtualInput = self.robloxServices.VirtualInputManager
			startLoop(self, "autokeypress", clickDelay, releaseDelay, function(down: boolean)
				virtualInput:SendKeyEvent(down, keyCode, false, game)
			end)
		end
	},
	{
		action = "unautokeypress|noautokeypress|unkeypress|nokeypress",
		description = "Stops autokeypress",
		run = function(self)
			stopLoop(self, "autokeypress")
		end
	}
}
