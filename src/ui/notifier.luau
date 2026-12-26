-- src/ui/notifier.luau
-- The notifications, in a stack next to the main window. There are two kinds of popup:
--   compact   a short message: a small box, that a tap closes. The same message again does not add another box, it
--             counts in the one on screen (x2, x3...)
--   card      a long message, a message with a copy button, an error, or a dialog: a title row with its buttons, and the
--             message under it, which scrolls when it is taller than the card
-- The Large Notifications box (Settings > Interface) turns the compact ones into cards.

local createService = require("./services/createService")
local executorEnv = require("../framework/environment/executor")
local themeService = require("./services/themeService")
local scaleObject = require("./utils/scaleObject")
local windowCorners = require("./utils/windowCorners")
local createIconButton = require("./elements/iconButton")

local connectionService = require("../framework/services/connectionService")
local robloxServices = require("../framework/services/rbxServices")
local settingsData = require("../storage/data/settings")
local config = require("../framework/config/ui/notifier")

local textHighlight = require("../utils/textHighlight")
local tools = require("../utils/tools")

local COMPACT = config.compact

-- the corners of the popup that is on an edge of the screen, and of every other one
local EDGE_CORNERS = {
	top = { topLeft = false, topRight = false, bottomLeft = true, bottomRight = true },
	bottom = { topLeft = true, topRight = true, bottomLeft = false, bottomRight = false },
}
local ALL_ROUNDED = { topLeft = true, topRight = true, bottomLeft = true, bottomRight = true }

-- Layout of a card: the message is under the title row, with BODY_BOTTOM px below it. So a card is the height of its
-- message (and of the buttons of a dialog) plus BODY_CHROME
local BODY_BOTTOM = 6
local BODY_RIGHT = 5
local BODY_CHROME = config.titleHeight + BODY_BOTTOM

local notifier = {
	container = nil,

	items = {},
	nextOrder = 0,

	queue = {},

	-- logical units from the stack's anchor to the edge of the screen (given by the UI, see setRoom)
	room = math.huge,
}

-- The colored bar at the left of every popup, always in the primary color
local function createBar(popup: GuiObject)
	-- The bar. A UICorner does not cut its children, and a bar this thin cannot have a corner as big as the one of the box
	-- (the radius stops at half of the width). So it is a wider piece with the same corners as the box, and a cover with
	-- the color of the box over it, barWidth to the right: what is left uncovered is the bar, with the curve of the box
	local pieceWidth = config.cornerRadius * 2

	createService.new("Frame", "Bar", popup, {
		BorderSizePixel = 0,
		Size = UDim2.new(0, pieceWidth, 1, 0),
		ThemeTag = {
			BackgroundColor3 = "Colors.Primary",
		},
		createService.new("UICorner", {
			CornerRadius = UDim.new(0, config.cornerRadius),
		}),
	})

	createService.new("Frame", "Cover", popup, {
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(COMPACT.barWidth, 0),
		Size = UDim2.new(0, pieceWidth, 1, 0),
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "Colors.Background",
		},
		createService.new("UICorner", {
			CornerRadius = UDim.new(0, config.cornerRadius),
		}),
	})
end

-- The small box of a short message. The box is a button, so a tap anywhere on it closes it
local function createCompact(parent, order)
	local popup = createService.new("TextButton", "Notification", parent, {
		AutoButtonColor = false,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = order,
		Size = UDim2.fromOffset(COMPACT.width, 0),
		Text = "",
		ThemeTag = {
			BackgroundColor3 = "Colors.Background",
		},
	})

	createService.new("UICorner", popup, {
		CornerRadius = UDim.new(0, config.cornerRadius),
	})

	createBar(popup)

	local left = COMPACT.barWidth + COMPACT.paddingX

	-- as tall as its text (AutomaticSize), and the box is fitted to that (see fitHeight)
	local textLabel = createService.new("TextLabel", "Text", popup, {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(left, COMPACT.paddingY),
		Size = UDim2.new(1, -(left + COMPACT.paddingX), 0, 0),
		Text = "",
		TextSize = COMPACT.textSize,
		ZIndex = 3,
		RichText = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ThemeTag = {
			Font = "Font.Normal",
			TextColor3 = "Colors.Text.Default",
		},
	})

	return popup, textLabel
end

-- "Title  message (x2)". The default title says nothing, so it is left out. A message with several lines goes under the
-- title, so its lines start at the same place
local function compactText(item): string
	local text = textHighlight:apply(item.message)

	if item.title ~= config.defaultTitle then
		local separator = if item.message:find("\n", 1, true) then "\n" else "  "
		text = `<b>{tools.escapeRichText(item.title)}</b>{separator}{text}`
	end
	if item.count > 1 then
		text ..= ` <b>(x{item.count})</b>`
	end

	return text
end

-- An icon of the title row. slot: its place from the right, starting at 0
local function createTitleButton(popup: GuiObject, name: string, iconName: string, slot: number, iconSize: number)
	return createIconButton(popup, name, iconName, { slot = slot, iconSize = iconSize, inset = 0, zIndex = 3 })
end

-- The "!" of an error. The color alone would not do: the player can pick a red primary color, and then every popup
-- has red in it. The mark is only on errors, whatever the colors are
local function createErrorBadge(popup: GuiObject, left: number)
	createService.new("TextLabel", "ErrorBadge", popup, {
		AnchorPoint = Vector2.new(0, 0.5),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(left, config.titleHeight / 2),
		Size = UDim2.fromOffset(config.badgeSize, config.badgeSize),
		Text = "!",
		TextSize = config.badgeSize - 1,
		ZIndex = 3,
		ThemeTag = {
			BackgroundColor3 = "Colors.Error",
			Font = "Font.Bold",
			TextColor3 = "Colors.Background",
		},
		createService.new("UICorner", {
			CornerRadius = UDim.new(0.5, 0),
		}),
	})
end

-- The card: a title row with its buttons, and the message under it. A message taller than the card scrolls.
-- options: { copyable, pinnable, isError, actionsHeight }. Returns its parts
local function createCard(parent, order, options)
	local popup = createService.new("Frame", "Notification", parent, {
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = order,
		Size = UDim2.fromOffset(config.size.X.Offset, 0),
		ThemeTag = {
			BackgroundColor3 = "Colors.Background",
		},
		createService.new("UICorner", {
			CornerRadius = UDim.new(0, config.cornerRadius),
		}),
	})
	createBar(popup)

	local parts = { popup = popup }
	local slots = 1

	parts.closeButton = createTitleButton(popup, "CloseButton", "lucide-custom-x", 0, config.closeSize)

	if options.pinnable then
		parts.pinButton, parts.pinIcon = createTitleButton(popup, "PinButton", "lucide-pin", slots, config.iconSize)
		slots += 1
	end
	if options.copyable then
		parts.copyButton, parts.copyIcon = createTitleButton(popup, "CopyButton", "lucide-clipboard-copy", slots, config.iconSize)
		slots += 1
	end

	local left = COMPACT.barWidth + COMPACT.paddingX
	local titleLeft = left

	if options.isError then
		createErrorBadge(popup, left)
		titleLeft += config.badgeSize + 5
	end

	parts.titleLabel = createService.new("TextLabel", "Title", popup, {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(titleLeft, 0),
		Size = UDim2.new(1, -(titleLeft + slots * config.titleHeight), 0, config.titleHeight),
		Text = "",
		TextSize = config.titleTextSize,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		ThemeTag = {
			Font = "Font.Bold",
			TextColor3 = "Colors.Text.Default",
		},
	})

	local scroll = createService.new("ScrollingFrame", "Description", popup, {
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(left, config.titleHeight),
		ScrollBarThickness = config.scrollBarThickness,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.new(1, -(left + BODY_RIGHT), 1, -(BODY_CHROME + options.actionsHeight)),
		ZIndex = 3,
		ThemeTag = {
			ScrollBarImageColor3 = "Colors.ScrollBar.Thumb",
		},
	})

	parts.scroll = scroll

	-- the message is as tall as its text (AutomaticSize), and the card is fitted to that (see fitHeight)
	parts.textLabel = createService.new("TextLabel", "Text", scroll, {
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(config.scrollBarThickness + 2), 0, 0),
		Text = "",
		TextSize = config.textSize,
		RichText = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 3,
		ThemeTag = {
			Font = "Font.Normal",
			TextColor3 = "Colors.Text.Default",
		},
	})

	return parts
end

-- The row of buttons of a dialog, at the bottom of the card. Each choice is { text, primary?, onTap? }.
-- Returns the buttons with their choices, so the popup can connect them
local function createActions(popup: Frame, choices, connections)
	local row = createService.new("Frame", "Actions", popup, {
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -BODY_BOTTOM, 1, -BODY_BOTTOM),
		Size = UDim2.new(1, -BODY_BOTTOM * 2, 0, config.actionHeight),
		ZIndex = 3,

		createService.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, config.actionGap),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})

	local buttons = {}

	for index, choice in choices do
		local primary = choice.primary == true

		local button = createService.new("TextButton", "Action", row, {
			AutoButtonColor = false,
			AutomaticSize = Enum.AutomaticSize.X,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Size = UDim2.fromOffset(0, config.actionHeight),
			Text = choice.text,
			TextSize = config.textSize,
			ZIndex = 4,
			ThemeTag = {
				BackgroundColor3 = if choice.primary then "Colors.Primary" else "Colors.Buttons.Default",
				Font = "Font.Normal",
				TextColor3 = "Colors.Text.Default",
			},

			createService.new("UICorner", {
				CornerRadius = UDim.new(0, config.bodyCornerRadius),
			}),
			createService.new("UIPadding", {
				PaddingLeft = UDim.new(0, config.actionPadding),
				PaddingRight = UDim.new(0, config.actionPadding),
			}),
			createService.new("UISizeConstraint", {
				MinSize = Vector2.new(config.actionMinWidth, 0),
			}),
		})

		-- the button lights up under the pointer: the main one gets a little see-through, the others take the holding colour
		local function paint(hovered: boolean)
			if primary then
				button.BackgroundTransparency = if hovered then 0.2 else 0
			else
				themeService:updateObjectProperties(button, {
					BackgroundColor3 = if hovered then "Colors.Buttons.Holding" else "Colors.Buttons.Default",
				})
			end
		end

		table.insert(connections, connectionService:Connect(button.MouseEnter, function()
			paint(true)
		end))
		table.insert(connections, connectionService:Connect(button.MouseLeave, function()
			paint(false)
		end))

		buttons[index] = button
	end

	return buttons
end

-- item.corners: the UICorners of a popup, each one with what its corners have now (see windowCorners.apply)
local function addCorner(item, object: GuiObject)
	table.insert(item.corners, { corner = object:FindFirstChildOfClass("UICorner"), last = {} })
end

local function setCorners(item, rounded)
	for _, entry in item.corners do
		windowCorners.apply(entry.corner, rounded, entry.last)
	end
end

local function disconnectItem(item)
	for _, connection in item.connections do
		connectionService:disconnect(connection)
	end

	table.clear(item.connections)
end

function notifier:getContainer(screenGui)
	if self.container then
		return self.container
	end

	local container = createService.new("Frame", "Notifications", screenGui, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(config.size.X.Offset, 0),
	})

	self.listLayout = createService.new("UIListLayout", container, {
		Padding = UDim.new(0, config.spacing),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	self.container = container

	-- a popup added or removed changes the height of the stack
	container.ChildAdded:Connect(function()
		self:refreshLayout()
	end)

	container.ChildRemoved:Connect(function()
		self:refreshLayout()
	end)

	local pending = self.queue
	self.queue = {}

	for _, item in pending do
		self:add(item.title, item.message, item.duration, item.choices, item.options)
	end

	return container
end

-- The height the popups take up right now, tween steps included (the layout puts a gap between them)
function notifier:getStackHeight()
	local container = self.container
	if not container then return 0 end

	local count = 0
	local height = 0

	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			count += 1
			height += child.Size.Y.Offset
		end
	end

	if count > 1 then
		height += (count - 1) * config.spacing
	end

	return height
end

-- Sizes the container to fit the popups, then lets the UI place the stack again
function notifier:refreshLayout()
	local container = self.container
	if not container then return end

	container.Size = UDim2.fromOffset(config.size.X.Offset, self:getStackHeight())

	if self.onLayoutChanged then
		self.onLayoutChanged()
	end
end

function notifier:tweenHeight(item, height)
	if item.tween then
		item.tween:Cancel()
	end

	local info = TweenInfo.new(config.tweenTime, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
	item.tween = robloxServices.TweenService:Create(item.frame, info, {
		Size = UDim2.fromOffset(item.width, height),
	})
	item.tween:Play()
end

-- The height a popup needs for its message: never shorter than the default size, never taller than
-- maxHeight, and never taller than the room beside the window
function notifier:wantedHeight(item)
	local scale = math.max(scaleObject:getScale(), 0.01)
	local textHeight = item.textLabel.AbsoluteSize.Y / scale -- px -> logical units

	if item.compact then
		return math.min(math.max(textHeight + COMPACT.paddingY * 2, COMPACT.minHeight), self.room)
	end

	-- a popup with buttons fits its message; the others are never shorter than the default size
	local minHeight = if item.actionsHeight > 0 then 0 else config.size.Y.Offset
	local height = math.max(textHeight + BODY_CHROME + item.actionsHeight, minHeight)
	return math.min(height, config.maxHeight, self.room)
end

-- Grows or shrinks a popup to fit its message. instant skips the animation (used when the room changes)
function notifier:fitHeight(item, instant)
	if item.removed or not item.textLabel then return end

	local height = self:wantedHeight(item)
	if height == item.height then return end
	item.height = height

	if instant then
		if item.tween then
			item.tween:Cancel()
		end

		item.frame.Size = UDim2.fromOffset(item.width, height)
	else
		self:tweenHeight(item, height)
	end
end

-- The UI tells the notifier how much room the stack has (logical units, from its anchor to the edge of the
-- screen). Every popup is fitted to it, and the oldest unpinned ones are dropped if the stack is still too tall
function notifier:setRoom(room: number)
	if room == self.room then return end
	self.room = room

	for _, item in self.items do
		self:fitHeight(item, true)
	end

	self:trimToRoom()
end

-- The UI says on which side of the window the stack is, so the narrower popups stay next to the window
function notifier:setSide(onRight: boolean)
	if not self.listLayout then return end

	self.listLayout.HorizontalAlignment = if onRight
		then Enum.HorizontalAlignment.Left
		else Enum.HorizontalAlignment.Right
end

-- The UI says which edge of the screen the stack is on ("top", "bottom" or nil). It is called every frame, so it only
-- does something when the edge changes
function notifier:setEdge(edge: string?)
	if edge == self.edge then return end

	self.edge = edge
	self:refreshEdge()
end

-- Only one popup can be on the edge: the newest one at the bottom, or the oldest one at the top. Its corners on that side
-- are flat, like the ones of the window. Called when the edge or the popups of the stack change, not every frame
function notifier:refreshEdge()
	local edge = self.edge
	local item = if edge == "bottom" then self.items[#self.items] elseif edge == "top" then self.items[1] else nil

	local previous = self.edgeItem
	if previous and previous ~= item and not previous.removed then
		setCorners(previous, ALL_ROUNDED)
	end

	self.edgeItem = item
	if item then
		setCorners(item, EDGE_CORNERS[edge])
	end
end

-- The height the popups in the stack take up, using their target heights (popups on their way out are not counted)
function notifier:liveHeight(): number
	local height = 0

	for _, item in self.items do
		height += item.height
	end

	if #self.items > 1 then
		height += (#self.items - 1) * config.spacing
	end

	return height
end

-- Drops the oldest unpinned popups while the stack is taller than the room. The newest popup always stays
function notifier:trimToRoom()
	while #self.items > 1 and self:liveHeight() > self.room do
		local oldest = nil

		for index, item in self.items do
			if index == #self.items then break end

			if not item.pinned then
				oldest = item
				break
			end
		end

		if not oldest then break end
		self:remove(oldest)
	end
end

function notifier:pin(item)
	if item.pinned or item.removed then return end
	item.pinned = true

	item.titleLabel.Text = item.title .. " (Pinned)"
	themeService:addObject(item.pinIcon, { ImageColor3 = "Colors.Primary" })

	local titleLabel = item.titleLabel
	task.spawn(function()
		titleLabel.TextTransparency = 0.5
		task.wait(config.flashTime)
		titleLabel.TextTransparency = 0
	end)
end

function notifier:remove(item)
	if item.removed then return end
	item.removed = true

	local index = table.find(self.items, item)
	if index then
		table.remove(self.items, index)
	end
	self:refreshEdge()

	disconnectItem(item)

	self:tweenHeight(item, 0)
	task.delay(config.tweenTime, function()
		item.frame:Destroy()
	end)
end

function notifier:trim()
	while #self.items > config.maxVisible do
		local oldest = nil

		for _, item in self.items do
			if not item.pinned then
				oldest = item
				break
			end
		end

		if not oldest then break end
		self:remove(oldest)
	end
end

-- Closes a popup after some time, counted again from now each time this is called
function notifier:closeAfter(item, seconds: number)
	local timer = {}
	item.timer = timer

	task.delay(seconds, function()
		if item.timer == timer and not item.pinned then
			self:remove(item)
		end
	end)
end

-- Whether a message fits the compact popup
local function isCompact(message, choices, options): boolean
	if choices ~= nil or (options ~= nil and (options.copy == true or options.error == true)) then return false end
	if settingsData:getValue(config.largeKey) == true then return false end

	local _, lineBreaks = message:gsub("\n", "")
	if lineBreaks >= COMPACT.maxLines then return false end

	return utf8.len(message) ~= nil and utf8.len(message) <= COMPACT.maxLength
end

function notifier:addCompact(title: string, message: string, duration)
	local seconds = if type(duration) == "number"
		then duration
		else COMPACT.baseTime + utf8.len(message) * COMPACT.timePerCharacter

	-- the same message is still on screen (a command in a loop, say): it counts there
	for _, item in self.items do
		if item.compact and item.title == title and item.message == message then
			item.count += 1
			item.textLabel.Text = compactText(item)
			self:closeAfter(item, seconds)
			return
		end
	end

	self.nextOrder += 1

	local item = {
		title = title,
		message = message,
		count = 1,
		compact = true,
		pinned = false,
		removed = false,
		connections = {},
		width = COMPACT.width,
		height = COMPACT.minHeight,
		actionsHeight = 0,
	}

	item.frame, item.textLabel = createCompact(self.container, self.nextOrder)
	item.textLabel.Text = compactText(item)

	table.insert(item.connections, connectionService:Connect(item.frame.Activated, function()
		self:remove(item)
	end))

	self:show(item)
	self:closeAfter(item, seconds)
end

-- Puts a new popup in the stack, and keeps its height fitted to its text
function notifier:show(item)
	-- the height of the text is only known once it is laid out, so the popup is fitted when it changes
	table.insert(item.connections, connectionService:Connect(item.textLabel:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:fitHeight(item)
	end))

	item.corners = {}
	addCorner(item, item.frame)

	-- the bar has the corners of the box, so it goes flat with it
	addCorner(item, item.frame:FindFirstChild("Bar"))
	addCorner(item, item.frame:FindFirstChild("Cover"))

	table.insert(self.items, item)
	self:refreshEdge()
	self:tweenHeight(item, item.height)

	-- the stack is laid out again while this popup grows or collapses
	item.frame:GetPropertyChangedSignal("Size"):Connect(function()
		self:refreshLayout()
	end)
	self:refreshLayout()

	self:trim()
	self:trimToRoom()
end

function notifier:add(title, message, duration, choices, options)
	message = tostring(message)

	if isCompact(message, choices, options) then
		self:addCompact(title, message, duration)
		return
	end

	self.nextOrder += 1

	local item = {
		title = title,
		compact = false,
		width = config.size.X.Offset,
		pinned = false,
		removed = false,
		connections = {},
		height = config.size.Y.Offset,
		actionsHeight = if choices then config.actionHeight + config.actionsTopGap else 0,
	}

	-- the copy button is only there when the popup asks for it (options.copy) and the executor can set the clipboard
	local copyable = options ~= nil and options.copy == true and executorEnv.setclipboard ~= nil

	-- a dialog without a duration stays until one of its buttons (or the close button) is tapped, so it cannot be pinned
	-- and is not timed. With a duration it is a notification like the others, with buttons
	local sticky = choices ~= nil and type(duration) ~= "number"
	item.pinned = sticky

	local parts = createCard(self.container, self.nextOrder, {
		copyable = copyable,
		pinnable = not sticky,
		isError = options ~= nil and options.error == true,
		actionsHeight = item.actionsHeight,
	})
	item.frame, item.titleLabel, item.textLabel = parts.popup, parts.titleLabel, parts.textLabel
	item.closeButton = parts.closeButton
	item.pinButton, item.pinIcon = parts.pinButton, parts.pinIcon
	item.copyButton, item.copyIcon = parts.copyButton, parts.copyIcon

	-- what the copy button copies: options.copyText when it is given, otherwise the message
	item.copyText = tostring(if options and options.copyText ~= nil then options.copyText else message)

	item.titleLabel.Text = title
	item.textLabel.Text = textHighlight:apply(message)

	if item.pinButton then
		table.insert(item.connections, connectionService:Connect(item.pinButton.Activated, function()
			self:pin(item)
		end))
	end

	if item.copyButton then
		table.insert(item.connections, connectionService:Connect(item.copyButton.Activated, function()
			self:copy(item)
		end))
	end

	if choices then
		local buttons = createActions(item.frame, choices, item.connections)

		for index, button in buttons do
			local choice = choices[index]

			table.insert(item.connections, connectionService:Connect(button.Activated, function()
				if item.removed then return end

				self:remove(item)

				if choice.onTap then
					choice.onTap()
				end
			end))
		end
	end

	table.insert(item.connections, connectionService:Connect(item.closeButton.Activated, function()
		self:remove(item)
	end))

	self:show(item)

	if not sticky then
		local seconds = if type(duration) == "number"
			then duration
			else math.clamp(COMPACT.baseTime + #message * COMPACT.timePerCharacter, config.defaultTime, config.maxTime)
		self:closeAfter(item, seconds)

		-- it does not close in the middle of the reading: scrolling the message starts the time again
		table.insert(item.connections, connectionService:Connect(parts.scroll:GetPropertyChangedSignal("CanvasPosition"), function()
			self:closeAfter(item, seconds)
		end))
	end
end

-- copies the text of a popup (its copyText, or else its message). The copy icon lights up for a moment
function notifier:copy(item)
	local setclipboard = executorEnv.setclipboard
	if setclipboard == nil or item.removed then return end

	setclipboard(item.copyText)
	themeService:addObject(item.copyIcon, { ImageColor3 = "Colors.Primary" })

	task.delay(config.copyFeedbackTime, function()
		if item.removed then return end
		themeService:addObject(item.copyIcon, { ImageColor3 = "Colors.Icons" })
	end)
end

-- options (optional) is a table. copy = true gives the popup a copy button, which copies copyText, or else the message.
-- error = true is for something that failed: it has a "!" before its title
function notifier:notify(title, message, duration, options)
	if type(message) ~= "string" then
		message, title, options, duration = title, config.defaultTitle, duration, message
	end
	
	if typeof(duration) == "table" then
		options, duration = duration, nil
	end
	
	title = tostring(title)

	if not self.container then
		table.insert(self.queue, { title = title, message = message, duration = duration, options = options })
		return
	end

	self:add(title, message, duration, nil, options)
end

-- A notification with buttons, to ask the player something (a confirmation, say). choices is a list of
-- { text = "Remove", primary = true, onTap = function() ... end }, shown from left to right. The popup stays until a
-- button is tapped, which closes it and then runs that button's onTap. Closing it with the X runs none of them.
-- With a duration (seconds) it closes by itself after that time, and can be pinned, like any notification.
function notifier:ask(title, message, choices, duration)
	title = tostring(title)

	if not self.container then
		table.insert(self.queue, { title = title, message = message, choices = choices, duration = duration })
		return
	end

	self:add(title, message, duration, choices)
end

function notifier:destroy()
	for _, item in self.items do
		disconnectItem(item)
	end

	table.clear(self.items)
	table.clear(self.queue)
	self.container = nil
	self.listLayout = nil
	self.edge = nil
	self.edgeItem = nil
end

return notifier
