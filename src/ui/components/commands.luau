local connectionService = require("../../framework/services/connectionService")
local robloxServices    = require("../../framework/services/rbxServices")
local playerService     = require("../../framework/services/playerService")
local createService     = require("../services/createService")
local commandData       = require("../../commands/systems/commandData")

local commandParser      = require("../../commands/systems/commandParser")
local commandRunner      = require("../../commands/systems/commandRunner")

local inputUtils   = require("../utils/inputUtils")
local assetsService = require("../services/assetsService")
local commandsList = require("../../commands/list")

local signal      = require("../../utils/signal")
local logger      = require("../../utils/logger")
local tools       = require("../../utils/tools")
local scaleObject = require("../utils/scaleObject")

local settingsData = require("../../storage/data/settings")
local cmdsColors = require("../../framework/config/ui/colors").commands
local simpleListKey = require("../../framework/settings").ui.simpleListKey
local isMobile = require("../../framework/environment/isMobile")

local userInputService = robloxServices.UserInputService
local runService       = robloxServices.RunService
local tweenService     = robloxServices.TweenService

local richFontSize     = tools.richFontSize
local colorFromRGB     = tools.colorFromRGB
local escapeRichText   = tools.escapeRichText

local commands = {}
commands.__index = commands

local DELETE_DEBOUNCE = 0.15
local SEARCH_BOX_ROWS = 2.50
local ARGS_GAP        = 2  -- spaces between the longest command name on screen and the column of the arguments
local ARGS_TRANSPARENCY = 0.45
local BAR_TEXT_X      = 5  -- where the text of the command bar starts
local FOCUS_FRAMES    = 6  -- frames the command bar keeps asking for the focus after a click, a correction or the prefix key
local SEND_WIDTH      = 24 -- the send button at the right of the command bar
local SEND_HEIGHT     = 18
local SEND_ICON_INSET = 3  -- space between the send icon and the edges of its button, so the icon is smaller than the bar
local SEND_MARGIN     = 5  -- space at the edges of the command bar, the same as on the left
local SEND_GAP        = 4  -- space between the command bar and the send button
local BAR_TWEEN_TIME  = 0.2 -- seconds the command bar takes to make room for the send button, or to go back to full width
-- the command bar at its original width (the one it has without the send button)
local BAR_FULL       = UDim2.new(1, -2 * SEND_MARGIN, 0, SEND_HEIGHT)
-- the command bar while the send button is shown: it gives the button and the gap its space on the right
local BAR_WITH_SEND  = UDim2.new(1, -(SEND_MARGIN + SEND_GAP + SEND_WIDTH + SEND_MARGIN), 0, SEND_HEIGHT)
local SWIPE_DOWN_MIN  = 50 -- px a finger must move down, from the top of the list, to minimize the window (the dock's DRAG_DOWN_MIN)

local function getCommand(commandName)
	return commandsList.lookup[commandName]
end

local function zerofloor(number)
	return math[(number < 0) and "ceil" or "floor"](number)
end

local function cleanInput(text)
	text = text:gsub("[\r\n]+$", "")
	text = text:gsub("[\r\n]+", " ")
	return text
end

-- PC: where each letter that was typed is in what the bar shows, in letters from its start. The bar can show more than what
-- was typed ("ib" shows "invisible", "goto u" shows "goto eu") or fewer spaces. Returns the columns (one more than the
-- letters: the last is the end of the text), the byte each letter starts at, and whether the letters are all together
local function mapColumns(text: string, shown: string, correction)
	local typedStarts, shownLetters = {}, {}

	for start in utf8.codes(text) do
		table.insert(typedStarts, start)
	end

	for start, code in utf8.codes(shown) do
		table.insert(shownLetters, { start = start, letter = utf8.char(code):lower() })
	end

	table.insert(typedStarts, #text + 1)

	local lowerText, lowerShown = text:lower(), shown:lower()
	local columns = {}
	local column = 0
	local searching = correction ~= nil

	for index = 1, #typedStarts - 1 do
		local start = typedStarts[index]
		local letter = lowerText:sub(start, typedStarts[index + 1] - 1)

		-- the word that has a suggestion is somewhere inside of the suggested one. What comes before a command name is part
		-- of the word too ("2^ib"), so it is looked for again without its first letters
		if searching and start >= correction.from and start <= correction.to and shownLetters[column + 1] then
			local word = lowerText:sub(start, correction.to)
			local found = lowerShown:find(word, shownLetters[column + 1].start, true)
			searching = found == nil

			while found and shownLetters[column + 1].start < found do
				column += 1
			end
		end

		columns[index] = column

		local at = shownLetters[column + 1]
		-- a space that is not shown takes no room
		if at and (letter ~= " " or at.letter == " ") then
			column += 1
		end
	end

	table.insert(columns, column)

	local together = true
	for index, value in columns do
		together = together and value - columns[1] == index - 1
	end

	return columns, typedStarts, together
end

-- true when one of the statements names a command that does not exist (an empty statement is not a wrong name)
local function hasInvalidCommandName(statements): boolean
	for _, info in statements do
		if info.empty then continue end
		if info.commandData == nil then return true end
	end

	return false
end

function commands:refresh(text: string, debounce: boolean?)
	self:syncCommandsData()
	local statements = self.parser:parse(text)
	self.parser:highlight(statements)

	self:updateSearchBoxHighlight()

	if debounce then
		self:scheduleSearchedCommand()
	else
		self.scrollToken += 1 -- a scroll that was waiting for the debounce is dropped, this one is the current one
		self:updateSearchedCommand()
	end
end

-- scrolls to the matching command once the user has stopped deleting for DELETE_DEBOUNCE seconds. Every deletion
-- restarts the wait, and a refresh that is not debounced replaces it (the token changes)
function commands:scheduleSearchedCommand()
	self.scrollToken += 1
	local token = self.scrollToken

	task.delay(DELETE_DEBOUNCE, function()
		if token ~= self.scrollToken then return end
		self:updateSearchedCommand()
	end)
end

function commands:applyCorrection()
	local cmdInput   = self.commandInput
	local correction = cmdInput.correction
	local raw        = cmdInput.rawText
	
	local newText = raw:sub(1, correction.from - 1) .. correction.text .. raw:sub(correction.to + 1)
	
	if settingsData:getValue("spaceAfterCorrection") then
		newText ..= " "
	end
	
	self:writeText(newText)
end

-- Gives the focus back to the command bar. A click on a command, a correction or the prefix key can take the focus
-- before the click or the key is finished with, so the box asks again on the next frames until it has it. A new
-- request ends an older one, and a box the user let go of on purpose is not kept after FOCUS_FRAMES frames
function commands:ensureFocus()
	local searchBox = self.searchBox
	if not searchBox then return end

	self.focusRequest = (self.focusRequest or 0) + 1
	local request = self.focusRequest

	task.spawn(function()
		for _ = 1, FOCUS_FRAMES do
			if request ~= self.focusRequest or not self.isEnabled then return end
			if searchBox:IsFocused() then return end

			self:captureFocus()
			runService.Heartbeat:Wait()
		end

		-- the focus never came: the box goes back to not being touched
		if request == self.focusRequest then
			self:updateBoxInteractable()
		end
	end)
end

-- Opens the command bar (the IY button, the prefix key, a tap on the bar). When the text that was last sent had a
-- command name that does not exist, and it is still in the bar, it is cleared first so the user starts over. Only the
-- name counts: a command with a wrong argument keeps its text. A click on a command or a correction does not come
-- through here (they use ensureFocus), because they write the text on purpose
function commands:openBar()
	self:clearInvalidText()
	self:ensureFocus()
end

function commands:clearInvalidText()
	local sentText = self.invalidSentText
	self.invalidSentText = nil

	if sentText ~= nil and cleanInput(self.searchBox.Text) == sentText then
		self:writeText("")
	end
end

-- sends what is in the command bar, as Enter does. Empty text sends nothing
function commands:sendText()
	local text = cleanInput(self.searchBox.Text)
	if not text:match("%S") then return end

	self:refresh(text)
	self:sendInputCommand()
end

-- the send button is shown only while the command bar has text and no focus (a tap outside, or a closed keyboard,
-- takes the focus away without sending). When it shows, the command bar makes room for it on the right; when it
-- hides, the command bar tweens back to its original width
function commands:updateSendButton()
	local sendButton = self.sendButton
	local searchBox  = self.searchBox
	if not (sendButton and searchBox) then return end

	local shown = not searchBox:IsFocused() and searchBox.Text:match("%S") ~= nil
	if shown == self.sendShown then return end

	self.sendShown = shown
	sendButton.Visible = shown
	self:tweenSearchBar(if shown then BAR_WITH_SEND else BAR_FULL)
end

-- tweens the width of the command bar. The search box follows it (updateSearchBoxPosition runs every frame)
function commands:tweenSearchBar(size: UDim2)
	local holder = self.searchBoxHolder
	if not holder then return end

	if self.barTween then
		self.barTween:Cancel()
		self.barTween = nil
	end

	if holder.Size == size then return end

	-- a bar that is not on screen (the window is hidden or not created) has no animation to show
	if not self.isEnabled then
		holder.Size = size
		return
	end

	local tween = tweenService:Create(holder, TweenInfo.new(BAR_TWEEN_TIME, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = size,
	})

	self.barTween = tween
	tween:Play()
end

-- The TextBox is invisible: what is seen is a TextLabel, because a TextBox can not have colors in its text.
--   PC      the box is inside the bar, right over the label (layoutBar), so a click puts the cursor where it was made
--   phone   the box is under the bar (updateSearchBoxPosition): Roblox moves the screen up to show it over the keyboard,
--           and that leaves the first commands in sight. It can only be touched while it has the focus: if it always
--           could, a tap in the game over it would open the keyboard when the window is hidden
-- It has to be on before the focus is asked for (captureFocus): on a PC a box that is not Interactable does not take the
-- focus, or loses it, and nothing is typed
function commands:updateBoxInteractable()
	self.searchBox.Interactable = self.searchBox:IsFocused() or (not isMobile and self.interactive)
end

function commands:captureFocus()
	local searchBox = self.searchBox
	if not searchBox then return end
	
	-- if searchBox:IsFocused() then
	-- 	searchBox:ReleaseFocus()
	-- 	task.wait()
	-- end
	
	if searchBox.Parent ~= nil then
		searchBox.Interactable = true
		searchBox:CaptureFocus()
	end
end

-- Turns the user's interactions with the command list on or off: clicking a command or the search bar, holding /
-- dragging the list and scrolling (wheel, scroll bar). The window itself is not affected, it can still be dragged
-- and tapped. Called by the interface from the dock: off while the window is minimized, back on once it is fully up
function commands:setInteractive(enabled: boolean)
	enabled = enabled == true
	if self.interactive == enabled then return end
	self.interactive = enabled

	self.scrollBar:setLocked(not enabled)

	-- the search bar must not keep the keyboard while the list can not be used
	if not enabled then
		local searchBox = self.searchBox

		if searchBox and searchBox:IsFocused() then
			searchBox:ReleaseFocus()
		end
	end

	self:updateBoxInteractable()
end

function commands:isInteractive(): boolean
	return self.interactive
end

function commands:awake()
	local cmdInput     = self.commandInput
	local searchBox    = self.searchBox
	local searchHolder = self.searchBoxHolder
	local marker       = self.inputMarker
	
	local placeholder = searchHolder.Placeholder

	connectionService:Connect(commandsList.changed, function()
		if self:syncCommandsData() then
			self:refresh(cleanInput(searchBox.Text))
		end
	end)
	
	local textChangedSignal = searchBox:GetPropertyChangedSignal("Text")
	
	local lastUpdatedMarker = 0
	
	local function updateMarker()
		if (tick() - lastUpdatedMarker) > 0.5 then
			marker.Visible = not marker.Visible
			lastUpdatedMarker = tick()
		end
	end
	
	local function closeSearchBox()
		if searchBox:IsFocused() then
			searchBox:ReleaseFocus()
		end
	end
	
	local function onEnterPressed()
		if cmdInput.correction then
			self:applyCorrection()
			self:ensureFocus()
			return true
		end
		
		-- shows the reason when the command can't run
		self:sendInputCommand()
		return false
	end
	
	local function updatePlaceholder()
		local visible = not searchBox:IsFocused() and #searchBox.Text == 0
		placeholder.Visible = visible

		self:updateSendButton()
	end
	
	self.commandClickedSignal:Connect(function(data)
		if not self.interactive then return end
		
		-- a command with arguments gets a space, so the user can type the first argument right away
		local name = data.aliases[1]
		self:writeText(if #data.args > 0 then `{name} ` else name)
		self:ensureFocus()
	end)
	
	connectionService:Connect(searchHolder.Activated, function()
		if not self.interactive then return end
		
		self:openBar()
	end)

	connectionService:Connect(self.sendButton.Activated, function()
		if not self.interactive then return end

		-- the bar gives up the focus it may still have, then sends what is written in it
		if searchBox:IsFocused() then
			searchBox:ReleaseFocus()
		end

		self:sendText()
	end)
	
	connectionService:Connect(searchBox.Focused, function()
		if self.onInteraction then self.onInteraction() end

		-- PC: a click goes straight to the box, not through openBar
		if not isMobile then self:clearInvalidText() end

		updatePlaceholder()
		self.markerConnection = connectionService:Connect(runService.Stepped, updateMarker)
		
		if #searchBox.Text == 0 then
			self:setComment("")
		end
	end)
	
	connectionService:Connect(searchBox.FocusLost, function(enterPressed)
		self:updateBoxInteractable()
		updatePlaceholder()
		marker.Visible = isMobile -- a PC shows it only while typing
		connectionService:disconnect(self.markerConnection)
		
		if enterPressed then
			self:refresh(cleanInput(searchBox.Text))
			onEnterPressed()
		end
	end)
	
	connectionService:Connect(textChangedSignal, function()
		if self.onInteraction then self.onInteraction() end

		local text = searchBox.Text

		-- a tab character is never part of a command (Tab accepts the suggestion instead)
		if text:find("\t") then
			searchBox.Text = (text:gsub("\t", ""))
			return
		end

		-- typing leaves the position in the history
		if self.historyIndex and text ~= self.historyText then
			self.historyIndex = nil
		end

		local isEnter = text:sub(-1) == "\n" or text:sub(-1) == "\r"
		
		if text:find("[\r\n]") then
			text = cleanInput(text)
			searchBox.Text = text
			
			if isEnter then
				self:refresh(text)
				
				if not onEnterPressed() then
					closeSearchBox()
				end
				return
			end
		end
		
		-- deleting: the scroll waits for the user to stop (DELETE_DEBOUNCE); typing follows at once
		local deleting = #text < #self.lastText
		self.lastText = text

		updatePlaceholder()
		self:refresh(text, deleting)
	end)

	-- PC: the cursor or the selection moved (arrows, a click, a drag). The marker does not blink while it moves
	if not isMobile then
		connectionService:Connect(searchBox:GetPropertyChangedSignal("CursorPosition"), function()
			self:layoutBar()

			if searchBox:IsFocused() then
				marker.Visible = true
				lastUpdatedMarker = tick()
			end
		end)

		connectionService:Connect(searchBox:GetPropertyChangedSignal("SelectionStart"), function()
			self:layoutBar()
		end)

		connectionService:Connect(searchBox.InputBegan, function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

			-- after the box has put the cursor where it thinks the click was
			task.defer(function()
				if searchBox:IsFocused() then
					self:placeCursor(input.Position.X)
				end
			end)
		end)
	end

	-- while the bar is focused: Up and Down browse the history, Tab takes the suggestion
	connectionService:Connect(userInputService.InputBegan, function(input)
		if not searchBox:IsFocused() then return end

		if input.KeyCode == Enum.KeyCode.Up then
			self:browseHistory(-1)
		elseif input.KeyCode == Enum.KeyCode.Down then
			self:browseHistory(1)
		elseif input.KeyCode == Enum.KeyCode.Tab and self.commandInput.correction then
			self:applyCorrection()
			self:ensureFocus()
		end
	end)
end

local HISTORY_LIMIT = 50

-- Runs the statements of the input in order (they are separated by "\"). The first one that fails stops the rest.
function commands:sendInputCommand()
	local cmdInput = self.commandInput

	-- remembers a wrong command name, so opening the bar again clears it (openBar)
	self.invalidSentText = if hasInvalidCommandName(cmdInput.statements) then cmdInput.rawText else nil

	if cmdInput.runError then
		self:setComment(cmdInput.runError, "error")
		return
	end

	local statements = cmdInput.statements

	for _, info in statements do
		if not info.commandData then return end
	end

	-- the command is sent: a swipe can minimize the window again (see dock:unlockSwipe)
	if self.onCommandSent then
		self.onCommandSent()
	end

	local rawText = cmdInput.rawText
	local failure, failedName = nil, nil

	for _, info in statements do
		local success, reason = pcall(function()
			self:runStatement(info)
		end)

		if not success then
			failure = reason
			failedName = info.commandData.name
			break
		end
	end

	if settingsData:getValue("clearOnEnter") then
		self:writeText("")
	end

	self.historyIndex = nil

	if failure then
		self:setComment(`failed - {failure}`, "error")
		logger:error(`failed to run command '{failedName}': {failure}`)
	else
		self:addToHistory(rawText)
	end
end

-- Runs one statement: a plain command, a loop ("count^delay^command") or a repeat ("!command"). See commandRunner.
function commands:runStatement(info)
	commandRunner.runStatement(info)
end

function commands:addToHistory(text: string)
	local line = (text or ""):match("^(.-)%s*$")

	if line == "" then return end

	local history = self.history

	if history[#history] == line then return end

	table.insert(history, line)

	if #history > HISTORY_LIMIT then
		table.remove(history, 1)
	end
end

-- Up (-1) goes to older commands, Down (1) to newer ones. Going past the newest one clears the bar.
function commands:browseHistory(direction: number)
	local history = self.history

	if #history == 0 then return end

	local index

	if self.historyIndex == nil then
		if direction > 0 then return end
		index = #history
	else
		index = self.historyIndex + direction
	end

	if index < 1 then
		index = 1
	end

	if index > #history then
		self.historyIndex = nil
		self:setSearchText("")
		return
	end

	self.historyIndex = index
	self:setSearchText(history[index])
end

function commands:setSearchText(text: string)
	self.historyText = text
	self:writeText(text)
end

-- sets the text from code (history, a correction, a clicked command, clear on enter). The list follows it at once,
-- it is not debounced like a deletion typed by the user
function commands:writeText(text: string)
	self.searchBox.Text = text
	self.lastText = text

	-- the cursor of a focused box stays where it was when its text is changed, which can be the middle of the new one
	if not isMobile and self.searchBox:IsFocused() then
		self.searchBox.CursorPosition = #text + 1
	end

	self:refresh(text)
end

function commands:create()
	self.searchBoxHolder = createService.new("ImageButton", {
		Size         = BAR_FULL,
		Position     = UDim2.new(0, SEND_MARGIN, 0, 0),
		AnchorPoint  = Vector2.new(0, 1),
		BorderSizePixel  = 0,
		ClipsDescendants = true,
		ThemeTag = { BackgroundColor3 = "Colors.Buttons.Default" },
		
		createService.new("UICorner", { CornerRadius = UDim.new(0, 6) }),
		
		createService.new("TextLabel", "Input", {
			Size             = UDim2.fromScale(0, 1),
			Position         = UDim2.new(0, 5, 0.5, 0),
			AnchorPoint      = Vector2.new(0, 0.5),
			TextXAlignment   = Enum.TextXAlignment.Left,
			TextYAlignment   = Enum.TextYAlignment.Center,
			AutomaticSize    = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			TextSize         = self.configs.textSize,
			Visible          = false,
			RichText         = true,
			ThemeTag = {
				TextColor3 = "Colors.Text.Default",
				Font       = "Font.MonoSpace"
			},
			createService.new("Frame", "Holder", {
				Size     = UDim2.fromScale(0, 1),
				Position = UDim2.fromScale(1, 0)
			}),
		}),

		createService.new("TextLabel", "Placeholder", {
			Size           = UDim2.new(1, -5, 1, 0),
			Position       = UDim2.new(0, 5, 0.5, 0),
			AnchorPoint    = Vector2.new(0, 0.5),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			BackgroundTransparency = 1,
			TextSize       = self.configs.textSize - 1,
			Text           = self.configs.placeholderText,
			ThemeTag = {
				TextColor3 = "Colors.Text.Dark",
				Font       = "Font.MonoSpace"
			},
		}),
	})
	
	local searchHolder = self.searchBoxHolder
	local inputHolder = searchHolder.Input.Holder

	self.inputMarker = createService.new("Frame", "Marker", inputHolder, {
		Size        = UDim2.new(0, 1.5, 1, -3),
		Position    = UDim2.new(1, 0.2, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BorderSizePixel = 0,
		Visible     = false,
		ThemeTag    = { BackgroundColor3 = "Colors.Primary" }
	})
	
	self.inputComment = createService.new("TextLabel", "Comment", inputHolder, {
		Size           = UDim2.fromScale(1, 1),
		Position       = UDim2.fromScale(1, 0.5),
		AnchorPoint    = Vector2.new(0, 0.5),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundTransparency = 1,
		TextSize       = self.configs.textSize,
		RichText       = true,
		Text           = "",
		ThemeTag = {
			TextColor3 = "Colors.Text.Default",
			Font       = "Font.MonoSpace"
		}
	})
	
	self.commandInfo = createService.new("TextLabel", "Info", {
		Size = UDim2.new(1, -25, 0, 0),
		Position = UDim2.new(0, 10, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = self.configs.textFont,
		TextSize = self.configs.textSize - 5,
		Visible = false,
		createService.new("UICorner", {
			CornerRadius = UDim.new(0, 4)
		}),
		ThemeTag = {
			BackgroundColor3 = "Colors.Buttons.Default",
			TextColor3 = "Colors.Text.Default"
		}
	})
	
	self.searchBox = createService.new("TextBox", "SearchBox", {
		BackgroundTransparency = 1,
		BorderSizePixel        = 0,
		TextTransparency       = 1,
		Size                   = UDim2.fromScale(1, 0),
		Position               = UDim2.fromScale(0, 0.4),
		ClearTextOnFocus       = false,
		ShowNativeInput        = false,
		TextSize               = 0,
		Text                   = "",
		MultiLine              = true,
		Interactable           = false, -- see updateBoxInteractable
		ThemeTag               = { Font = "Font.MonoSpace" }
	})

	if isMobile then
		-- never touched: the command bar button gives it the focus (captureFocus). The window is drawn above it
		self.searchBox.ZIndex = 0
	else
		-- the same text as the label, so each letter of the box is under the one that is seen
		self.searchBox.ZIndex = 2
		self.searchBox.TextSize = self.configs.textSize
		self.searchBox.TextXAlignment = Enum.TextXAlignment.Left
		self.searchBox.TextYAlignment = Enum.TextYAlignment.Center
		self.searchBox.Size = UDim2.fromScale(1, 1)
		self.searchBox.AnchorPoint = Vector2.new(0, 0.5)

		self.boxPadding = createService.new("UIPadding", self.searchBox, {})

		-- drawn here for the same reason the text is: what the box draws is as invisible as its text
		self.inputMarker.Parent = searchHolder
		self.inputMarker.ZIndex = 3
		self.inputSelection = createService.new("Frame", "Selection", searchHolder, {
			AnchorPoint            = Vector2.new(0, 0.5),
			BackgroundTransparency = 0.65,
			BorderSizePixel        = 0,
			Visible                = false,
			ThemeTag               = { BackgroundColor3 = "Colors.Primary" }
		})
	end
	
	self.commandsFolder = createService.new("Folder", "Commands")

	self:createSendButton()
end

-- the button at the right of the command bar that sends what is written in it (see updateSendButton)
function commands:createSendButton()
	-- the button is the same height as the command bar, with the bar's background. The icon is a child inset by
	-- SEND_ICON_INSET: an ImageButton would draw its icon across its whole size, which made it as tall as the bar
	local sendButton = createService.new("TextButton", "Send", {
		AnchorPoint     = Vector2.new(1, 1),
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Position        = UDim2.new(1, -SEND_MARGIN, 0, 0),
		Size            = UDim2.new(0, SEND_WIDTH, 0, SEND_HEIGHT),
		Text            = "",
		Visible         = false, -- no text yet: updateSendButton shows it when there is text and no focus
		ThemeTag = {
			BackgroundColor3 = "Colors.Buttons.Default", -- the command bar's own background
		},

		createService.new("UICorner", {
			CornerRadius = UDim.new(0, 4), -- square with soft corners, to match the command bar
		}),
	})

	local sendIcon = createService.new("ImageLabel", "Icon", sendButton, {
		AnchorPoint            = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position               = UDim2.fromScale(0.5, 0.5),
		ScaleType              = Enum.ScaleType.Fit,
		Size                   = UDim2.new(1, -2 * SEND_ICON_INSET, 1, -2 * SEND_ICON_INSET),
		ThemeTag = {
			ImageColor3 = "Colors.Icons",
		},
	})

	assetsService:loadImage(sendIcon, "lucide-send")

	self.sendIcon = sendIcon
	self.sendButton = sendButton
	self.sendShown  = false
end

function commands:createCommandsData()
	local present = {}
	local data = {}
	for pos, command in commandsList.original do
		local cmdData = command.commandData or commandData.new(command)
		command.commandData  = cmdData
		cmdData.position     = pos - 1
		present[command] = true
		table.insert(data, cmdData)
	end
	for _, command in self.renderedCommands or {} do
		if not present[command] then
			local cmdData = command.commandData
			if cmdData and cmdData.element then cmdData.element:Destroy() end
			command.commandData = nil
		end
	end
	self.commandsData = data
	self.renderedCommands = table.clone(commandsList.original)
	self.commandsRevision = commandsList.revision or 0
	self.hoveredCommand = nil
	self:clearHoverDescription()
end

function commands:syncCommandsData(): boolean
	if self.commandsRevision == (commandsList.revision or 0) then return false end
	self:createCommandsData()
	self.scrollBar:setTotalSpace(self:calculateTotalSpace())
	if self.isEnabled then self:updateElements() end
	return true
end

function commands:updateSearchBoxHighlight()
	local text         = self.commandInput.highlightText
	local searchHolder = self.searchBoxHolder
	local input        = searchHolder.Input
	local scale        = scaleObject:getScale()
	
	input.Text    = text
	input.Visible = #text > 0

	if not isMobile then
		self:layoutBar()
		return
	end
	
	local totalHolderWidth   = searchHolder.AbsoluteSize.X * scale
	local halfHolderWidth    = totalHolderWidth / 2
	local currentInputWidth  = input.AbsoluteSize.X * scale
	
	if currentInputWidth <= halfHolderWidth then
		input.AnchorPoint = Vector2.new(0, 0.5)
		input.Position    = UDim2.new(0, 5, 0.5, 0)
	else
		input.AnchorPoint = Vector2.new(1, 0.5)
		input.Position    = UDim2.new(0.5, 0, 0.5, 0)
	end
end

-- PC: places the label, the marker, the selection and the box from the real position of the cursor. The font is monospace,
-- so a width is a number of letters. A text that does not fit scrolls just enough to show the cursor; with the cursor at
-- its end, the right half of the bar is left free for the comment (the arguments, the reason of an error)
function commands:layoutBar()
	local searchBox = self.searchBox
	local holder    = self.searchBoxHolder
	local input     = holder.Input
	local text      = if utf8.len(searchBox.Text) then searchBox.Text else ""
	local shown     = if input.Visible then input.ContentText else ""
	local scale     = math.max(scaleObject:getScale(), 0.01)

	local barWidth  = holder.AbsoluteSize.X / scale
	local textWidth = if #shown > 0 then input.AbsoluteSize.X / scale else 0
	local letter    = textWidth / math.max(utf8.len(shown) or #shown, 1)

	local columns, starts, together = mapColumns(text, shown, self.commandInput.correction)
	local last = #columns

	-- a position of the box (bytes from 1, -1 without a cursor) as pixels of the label. nil when there is none
	local function toPixels(position: number): number?
		local index = table.find(starts, position)
		return if index then columns[index] * letter else nil
	end

	local cursor  = searchBox.CursorPosition
	local cursorX = toPixels(cursor) or columns[last] * letter
	local atEnd   = cursor < 1 or cursor > #text
	local endView = barWidth / 2 - BAR_TEXT_X
	local scroll  = math.min(self.barScroll, math.max(textWidth - endView, 0))

	if atEnd then
		scroll = math.min(math.max(scroll, textWidth - endView), cursorX)
	else
		scroll = math.max(math.min(scroll, cursorX), cursorX - (barWidth - 2 * BAR_TEXT_X))
	end

	scroll = math.max(scroll, 0)
	self.barScroll = scroll

	local x = BAR_TEXT_X - scroll

	input.AnchorPoint = Vector2.new(0, 0.5)
	input.Position    = UDim2.new(0, x, 0.5, 0)
	self.inputMarker.Position = UDim2.new(0, x + cursorX, 0.5, 0)

	local anchorX   = toPixels(searchBox.SelectionStart)
	local selection = self.inputSelection

	selection.Visible = anchorX ~= nil and cursor >= 1 and anchorX ~= cursorX
	if selection.Visible then
		selection.Position = UDim2.new(0, x + math.min(anchorX, cursorX), 0.5, 0)
		selection.Size     = UDim2.new(0, math.abs(cursorX - anchorX), 1, -3)
	end

	-- the box takes the whole bar, so a click anywhere in it is a click in the text. Its text starts where the typed letters
	-- are, and it is always wider than them, so it never scrolls on its own
	local textX = x + (columns[last] - (last - 1)) * letter
	self.boxPadding.PaddingLeft = UDim.new(0, math.max(textX, 0))
	searchBox.Position = UDim2.new(0, math.min(textX, 0), 0.5, 0)
	searchBox.Size     = UDim2.new(0, textWidth + 2 * barWidth, 1, 0)

	self.barColumns = { columns = columns, starts = starts, together = together, letter = letter * scale }
end

-- PC: a click puts the cursor at the letter under the pointer. The box does it on its own while the typed letters are all
-- together; with letters of a suggestion between them ("goto u" shows "goto eu") the position is found here
function commands:placeCursor(pointerX: number)
	local bar = self.barColumns
	if not bar or bar.together or bar.letter <= 0 then return end

	local column = (pointerX - self.searchBoxHolder.Input.AbsolutePosition.X) / bar.letter
	local best = 1

	for index, value in bar.columns do
		if math.abs(value - column) < math.abs(bar.columns[best] - column) then
			best = index
		end
	end

	self.searchBox.CursorPosition = bar.starts[best]
end

-- places the search box a few command rows under the command bar, in screen pixels, and keeps it inside the ScreenGui:
-- a box that is off the screen can not take the focus. It runs every frame while the bar is enabled (see enable)
function commands:updateSearchBoxPosition()
	local searchBox    = self.searchBox
	local searchHolder = self.searchBoxHolder
	local screenGui    = self.screenGui
	local mainFrame    = self.scrollHolder and self.scrollHolder.Parent -- the window, the scroll holder is its child

	if not self.isEnabled or not (searchBox and searchHolder and screenGui and mainFrame) then return end

	local screenSize = screenGui.AbsoluteSize
	local scale      = math.max(scaleObject:getScale(), 0.01)

	-- where the window is, from its Position (the same numbers the dock uses to place it). The offsets are multiplied
	-- by the UIScale, the scale fractions are shares of the screen
	local framePos = mainFrame.Position
	local frameX   = framePos.X.Scale * screenSize.X + framePos.X.Offset * scale
	local frameY   = framePos.Y.Scale * screenSize.Y + framePos.Y.Offset * scale

	-- where the bar is inside the window: a difference of two AbsolutePositions, so whatever they both have in common
	-- (like the top bar inset) cancels out
	local barX = frameX + (searchHolder.AbsolutePosition.X - mainFrame.AbsolutePosition.X)
	local barY = frameY + (searchHolder.AbsolutePosition.Y - mainFrame.AbsolutePosition.Y)

	-- the bar's size, but never bigger than the screen and never 0 px (a 0 px box can not take the focus)
	local holderSize = searchHolder.AbsoluteSize
	local width  = math.max(math.min(holderSize.X, screenSize.X), 1)
	local height = math.max(math.min(holderSize.Y, screenSize.Y), 1)

	local rowsGap = self:calculateLabelSize() * SEARCH_BOX_ROWS * scale
	
	local x = math.clamp(barX, 0, math.max(screenSize.X - width, 0))
	local y = math.clamp(barY + height + rowsGap, 0, math.max(screenSize.Y - height, 0))

	-- the ScreenGui's UIScale multiplies the offsets of its children, so the pixels are divided by the scale
	local position = UDim2.fromOffset(x / scale, y / scale)
	local size     = UDim2.fromOffset(width / scale, height / scale)

	-- written only when it changes, so the TextBox is not re-laid out every frame
	if searchBox.Position ~= position or searchBox.Size ~= size then
		searchBox.Position = position
		searchBox.Size     = size
	end
end

function commands:updateSearchedCommand()
	self:syncCommandsData()
	local bestMatch   = self.commandInput.bestMatch
	local commandName = self.commandInput.commandName
	if commandName == "" then return end

	local command = getCommand(commandName)
		or (bestMatch and getCommand(bestMatch))

	if command and command.commandData then
		self.scrollBar:scrollTo(command.commandData.position)
	end
end

function commands:setComment(text, color)
	if color ~= nil then
		text = commandParser.colorFromName(text, color)
	end
	
	self.inputComment.Text    = text
	self.inputComment.Visible = #text > 0
end

function commands:updateElementColor(element, elementPos)
	local transparency = if elementPos % 2 == 1 then 1 else 0.96
	element.BackgroundTransparency = transparency
end

function commands:updateElements()
	local elementPos     = 0
	local longestCommand = 0
	local visibleCommands = {}
	local scrollBar       = self.scrollBar
	local commandsFolder  = self.commandsFolder

	for pos, cmdData in self.commandsData do
		local isVisible = scrollBar:isVisible(cmdData.position)
		
		if not isVisible then
			if cmdData.element then cmdData.element.Parent = nil end
			continue
		end
		
		local element = cmdData.element
		if not element then
			element = self:createCommandElement(cmdData)
			cmdData.element = element
		end
		
		if not cmdData.isSection then
			if #cmdData.args > 0 and #cmdData.name > longestCommand then
				longestCommand = #cmdData.name
			end
			table.insert(visibleCommands, cmdData)
		end
		
		self:updateElementColor(element, pos)
		element.Parent   = commandsFolder
		element.Position = UDim2.fromOffset(
			0,
			elementPos * (element.Size.Y.Offset + self.configs.padding)
		)
		elementPos += 1
	end
	
	for key, cmdData in visibleCommands do
		self:updateDisplayName(cmdData, longestCommand + ARGS_GAP)
	end
	
	self.visibleCommands = visibleCommands
end

-- writes the rows on screen again (the Simple Command List switch changed)
function commands:redraw()
	if self.isEnabled then
		self:updateElements()
	end
end

function commands:setCommandInfo(text)
	text = text or ""
	
	if text == "" then
		self.commandInfo.Visible = false
		return
	end
	
	self.commandInfo.Visible = true
	self.commandInfo.Text = text
end

function commands:createSection(data)
    -- table.foreach(data, print)
    
    local sectionLabel = createService.new("TextLabel", "Command", {
		Size                = UDim2.fromScale(1, 1),
		Position            = UDim2.fromOffset(5, 0),
		BackgroundTransparency = 1,
		TextXAlignment      = Enum.TextXAlignment.Left,
		TextYAlignment      = Enum.TextYAlignment.Center,
		RichText            = true,
		TextSize            = self.configs.textSize - 3,
		Text                = `<b>#{data.sectionName}</b>`,
		ThemeTag = {
			TextColor3 = "Colors.Text.Darker",
			Font       = "Font.MonoSpace"
		},
	})
    
	return createService.new("Frame", {
		Size = UDim2.new(1, 0, 0, self.configs.labelSize),
		BackgroundTransparency = 1,
		
		sectionLabel
	})
end

function commands:createCommandElement(data)
	if data.isSection then
		return self:createSection(data)
	end

	local commandLabel = createService.new("TextLabel", "Command", {
		Size                = UDim2.fromScale(0, 1),
		Position            = UDim2.fromOffset(5, 0),
		BackgroundTransparency = 1,
		TextXAlignment      = Enum.TextXAlignment.Left,
		AutomaticSize       = Enum.AutomaticSize.X,
		RichText            = true,
		TextSize            = self.configs.textSize,
		ThemeTag = {
			TextColor3 = "Colors.Text.Default",
			Font       = "Font.MonoSpace"
		},
	})

	return createService.new("Frame", {
		Size                = UDim2.new(1, 0, 0, self.configs.labelSize),
		AutomaticSize       = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		commandLabel
	})
end

function commands:createCommandDescription(data)
	if data.isSection then return end
	if not data.description then return end
	
	local descriptionLabel = createService.new("TextLabel", "Description", {
		Size               = UDim2.fromScale(1, 1),
		Position           = UDim2.fromOffset(25, 0),
		BackgroundTransparency = 1,
		TextXAlignment     = Enum.TextXAlignment.Left,
		RichText           = true,
		TextSize           = self.configs.textSize,
		ThemeTag = {
			TextColor3 = "Colors.Text.Dark",
			Font       = "Font.MonoSpace"
		},
	})
	
	return createService.new("Frame", "Description", {
		Size = UDim2.new(1, -30, 0, self.configs.labelSize),
		BackgroundTransparency = 1,
		descriptionLabel
	})
end

function commands:getCommandColor(cmdName, cmdData)
	local command = getCommand(cmdName)
	if not command then return cmdName end
	
	local colorName =
		if type(command.run) ~= "function" then "undefined"
		elseif cmdData.isClient then "client"
		elseif cmdData.isDeprecated then "deprecated"
		else nil
	
	if colorName ~= nil then
		cmdName = colorFromRGB(cmdName, cmdsColors[colorName])
	end
	
	return cmdName
end

-- the arguments of a row. They are colored like code, and lose their types when the row would be cut at the right side.
-- With the Simple Command List switch on, they are only dimmed names
function commands:getArgsText(args, argsColumn: number): string
	if settingsData:getValue(simpleListKey) == true then
		local names = self.parser:argNames(args)
		return if names == "" then "" else `<font transparency="{ARGS_TRANSPARENCY}">{escapeRichText(names)}</font>`
	end

	local text = self.parser:highlightArgsType(args)
	local length = #text:gsub("<[^>]->", "")

	return if argsColumn + length > self.configs.rowChars then self.parser:highlightArgsType(args, true) else text
end

-- the row of a command: its name, and its arguments on the column they share with the other rows
function commands:updateDisplayName(cmdData, argsColumn)
	local text     = self:getCommandColor(cmdData.name, cmdData)
	local argsText = self:getArgsText(cmdData.args, argsColumn)

	if argsText ~= "" then
		text ..= string.rep(" ", argsColumn - #cmdData.name) .. argsText
	end
	
	if cmdData.isHolding then
		cmdData.originalText = text
	else
		self:setCommandText(cmdData, text)
	end
end

function commands:setCommandText(cmdData, text)
	local element = cmdData.element
	if not element then return end
	
	element.Command.Text = text
end

function commands:getCommandText(cmdData)
	local element = cmdData.element
	return element and element.Command.Text or ""
end

function commands:calculateTotalSpace()
	return #self.commandsData
end

function commands:calculateVisibleSpace()
	-- the Size of the holder, not an AbsoluteSize: that one is multiplied by the UI scale, and the rows are not, so once
	-- the window is on the screen it would count the wrong number of rows for any scale but 1
	return math.floor(self.scrollHolder.Size.Y.Offset / self:calculateLabelSize())
end

function commands:calculateLabelSize()
	return self.configs.padding + self.configs.labelSize
end

function commands:getElementMouseIn()
	for _, data in self.visibleCommands do
		if playerService:isMouseInGuiObject(data.element) then
			return data
		end
	end
end

function commands:horizontalScroll(xOffset)
	for _, cmdData in self.visibleCommands do
		local element = cmdData.element
		
		element.Position = UDim2.fromOffset(
			math.min(element.Position.X.Offset + xOffset, 0),
			element.Position.Y.Offset
		)
	end
end

-- PC: the command under the pointer shows its description on the comment line (under the search bar), and the line
-- goes back to what it was when the pointer leaves. The line is only taken when it is empty, so typing, errors and
-- the reasons a command cannot run are never replaced.
-- returns false when the line is in use by something else
function commands:showHoverDescription(description: string): boolean
	local comment = self.inputComment
	local showing = self.hoverText ~= nil and comment.Text == self.hoverText

	if not showing then
		if comment.Text ~= "" then
			self.hoverText = nil
			return false
		end

		self.savedComment = comment.Text
	end

	self.hoverText = commandParser.colorFromName(description, "comment")
	comment.Text = self.hoverText
	comment.Visible = true
	return true
end

function commands:clearHoverDescription()
	if self.hoverText == nil then return end

	local comment = self.inputComment

	-- the line was changed since (the person typed, or a new message came): it is left as it is
	if comment.Text == self.hoverText then
		comment.Text = self.savedComment or ""
		comment.Visible = #comment.Text > 0
	end

	self.hoverText = nil
	self.savedComment = nil
end

function commands:updateHoverDescription()
	local hovered = nil

	if self.interactive and playerService:isMouseInGuiObject(self.scrollContainer) then
		hovered = self:getElementMouseIn()
	end

	local description = hovered and hovered.description
	if not description then
		self.hoveredCommand = nil
		self:clearHoverDescription()
		return
	end

	if hovered == self.hoveredCommand then return end

	-- when the line is in use, the command is tried again on the next frame, so the description shows once it is free
	if self:showHoverDescription(description) then
		self.hoveredCommand = hovered
	end
end

function commands:startedHoldingContainer(input)
	if not self.interactive then return end
	if not inputUtils.isPressingInput(input) then return end
	if self.scrollBar:isScrollBarDisabled() then return end

	self.scrollAxis = nil
	self.scrollBar:disableScroll()

	local playerMouse = playerService:getMouse()
	local lblSize     = self:calculateLabelSize()
	local cmdData     = self:getElementMouseIn()
	local clickedAt   = tick()
	
	if cmdData and cmdData.description then
		cmdData.isHolding = true
		
		local desc = self.parser.colorFromName(cmdData.description, "comment")
		
		cmdData.originalText = self:getCommandText(cmdData)
		self:setCommandText(cmdData, desc)
	end
	
	local lastMouseY = playerMouse.Y
	local lastMouseX = playerMouse.X

	-- a swipe down from the top of the list minimizes the window (commands.onSwipeDown). It counts only when the list was
	-- at its top when the finger came down, so scrolling the list is never a swipe
	local startMouseY  = playerMouse.Y
	local swipeFromTop = self.scrollBar.index <= 0
	local downTravel   = 0 -- how far the finger is below where it came down (px), as of the last move
	local swiped       = false

	local mouseEvent

	local function disconnect()
		self.scrollBar:enableScroll()

		-- let go after a swipe down: the window minimizes, and the press is not a click on a command
		if swipeFromTop and self.scrollAxis == "y" and downTravel >= SWIPE_DOWN_MIN and self.onSwipeDown then
			swiped = true
			self.onSwipeDown(downTravel)
		end
		
		if cmdData then
			cmdData.isHolding = nil
			
			if cmdData.originalText then
				self:setCommandText(cmdData, cmdData.originalText)
				cmdData.originalText = nil
			end
			
			if (tick() - clickedAt) <= 0.15 and not swiped then
				self.commandClickedSignal:Fire(cmdData)
			end
		end
		
		if mouseEvent   then mouseEvent:Disconnect()   end
	end

	inputUtils.onReleaseEvent(disconnect)
	
	mouseEvent = inputUtils.onMouseEvent(function(inp)
		-- the window was minimized in the middle of the hold
		if not self.interactive then return end
		downTravel = playerMouse.Y - startMouseY
		
		local deltaX = playerMouse.X - lastMouseX
		local deltaY = playerMouse.Y - lastMouseY
		
		if not self.scrollAxis then
			if math.abs(deltaX) > 4 or math.abs(deltaY) > 4 then
				self.scrollAxis = math.abs(deltaX) > math.abs(deltaY) and "x" or "y"
			end
			return
		end
		
		if self.scrollAxis == "x" then
			local xOffset = zerofloor(deltaX / 3)
			if math.floor(xOffset) ~= 0 then
				self:horizontalScroll(xOffset)
				lastMouseX = playerMouse.X
			end
		else
			local yOffset = zerofloor(deltaY / lblSize)
			if math.floor(yOffset) ~= 0 then
				self.scrollBar:scrollTo(self.scrollBar.index - yOffset)
				lastMouseY = playerMouse.Y
			end
		end
	end)
end

function commands:update()
	self:syncCommandsData()
	self.scrollBar:setVisibleSpace(self:calculateVisibleSpace())
	self.scrollBar:setTotalSpace(self:calculateTotalSpace())
	self:updateElements()
end

function commands:enable()
	if self.isEnabled then return end
	local container = self.scrollContainer
	self.isEnabled = true

	self.commandsFolder.Parent  = container
	self.searchBox.Parent       = if isMobile then self.screenGui else self.searchBoxHolder
	self.searchBoxHolder.Parent = self.scrollHolder
	self.sendButton.Parent      = self.scrollHolder
	self.commandInfo.Parent     = self.scrollHolder

	self.scrollConnection = self.scrolledSignal:Connect(function()
		self:updateElements()
	end)

	self.containerConnection = container.InputBegan:Connect(function(input)
		self:startedHoldingContainer(input)
	end)

	self:update()
	self:updateBoxInteractable()

	-- the bar moves with the window (drag, dock), so the search box of a phone follows it every frame
	if isMobile then
		self:updateSearchBoxPosition()

		self.searchBoxConnection = connectionService:Connect(runService.RenderStepped, function()
			self:updateSearchBoxPosition()
		end)
	end

	-- PC: hovering a command shows its description (there is no pointer on a phone)
	if not isMobile then
		self.hoverConnection = connectionService:Connect(runService.RenderStepped, function()
			self:updateHoverDescription()
		end)
	end
end

function commands:disable()
	if not self.isEnabled then return end
	self.isEnabled = false

	self.commandsFolder.Parent  = nil
	self.searchBox.Parent       = nil
	self.searchBoxHolder.Parent = nil
	self.sendButton.Parent      = nil
	self.commandInfo.Parent     = nil

	connectionService:disconnect(self.containerConnection)
	connectionService:disconnect(self.markerConnection)
	connectionService:disconnect(self.scrollConnection)
	connectionService:disconnect(self.searchBoxConnection)
	connectionService:disconnect(self.hoverConnection)

	self.hoveredCommand = nil
	self:clearHoverDescription()
end

function commands.new(config)
	local function cfg(name)
		return assert(config.configs[name], `missing config.configs['{name}']`)
	end
	
	local self = setmetatable({
		scrollContainer = config.scrollContainer,
		scrolledSignal  = config.scrolledSignal,
		scrollHolder    = config.scrollHolder,
		scrollBar       = config.scrollBar,
		screenGui       = config.screenGui,
		
		configs = {
			placeholderText = cfg("placeholderText"),
			padding = cfg("padding"),
			labelSize = cfg("labelSize"),
			rowChars  = cfg("rowChars"),
			textSize = cfg("textSize")
		},
		
		commandClickedSignal = signal.new(),
		
		interactive = true, -- the dock turns it off right away (the window starts minimized)
		
		commandInput = {
			bestMatch       = nil,
			bestMatches     = {},
			searchResult    = {},
			isValidCommand  = false,
			highlightText   = "",
			noHighlightText = "",
			fullCommandText = "",
			commandName     = ""
		},
		
		visibleCommands = {},
		commandsData    = {},
		history         = {},
		historyIndex    = nil,
		historyText     = "",
		lastText        = "", -- the text the bar had at the last change, to tell a deletion from typing
		invalidSentText = nil, -- the text last sent with a command name that does not exist (openBar clears it)
		barScroll       = 0,  -- how much a text that does not fit in the command bar is moved to the left (layoutBar)
		scrollToken     = 0,  -- counts the scrolls of the debounce; a scroll that is not the latest does nothing
	}, commands)
	
	self.parser = commandParser.new(self.commandInput, function(text, color)
		return self:setComment(text, color)
	end)
	
	return self
end

return commands
