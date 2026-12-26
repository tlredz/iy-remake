-- src/framework/config/ui/notifier.luau
-- Settings of the notification popups (src/ui/notifier.luau).

local corners = require("./corners")

return {
	-- how long a card stays open when no duration is given: at least defaultTime, more for a longer message (the times of
	-- the compact popup), up to maxTime. And the default title
	defaultTime = 5,
	maxTime = 12,
	defaultTitle = "Notification",

	-- popup size (the height is the smallest a popup gets: it grows to fit its message, up to maxHeight,
	-- and never past the room beside the main window), rounded corners, top bar height and icon size
	size = UDim2.fromOffset(250, 40),
	maxHeight = 160, -- a taller message scrolls
	scrollBarThickness = 3,
	cornerRadius = corners.radius,
	bodyCornerRadius = 6, -- the buttons of a dialog
	titleHeight = 20,
	iconSize = 11,
	closeSize = 8, -- the X (see config/ui/icons for why it is smaller)
	badgeSize = 12, -- the "!" of an error

	-- text sizes
	titleTextSize = 14,
	textSize = 13,

	-- the compact popup: one small box with the title and the message together, for short messages. It has no buttons:
	-- a tap closes it. A message with more than maxLength characters, one with a copy button and a dialog use the card
	-- above. Its time grows with the message: baseTime plus timePerCharacter for each character
	compact = {
		width = 190,
		maxLength = 100,
		maxLines = 4,
		minHeight = 20, -- one line is as tall as the top bar, so it lines up with the minimized window
		textSize = 13,
		paddingX = 7,
		paddingY = 3,
		barWidth = 3, -- the colored bar at its left side. It follows the rounded corners of the box
		baseTime = 2.5,
		timePerCharacter = 0.03,
	},

	-- the saved flag of the Large Notifications box (Settings > Interface): every popup is a card while it is on
	largeKey = "interface.largeNotifications",

	-- the vertical stack: space between popups, gap to the main window, and how many popups fit
	spacing = 4,
	gapToWindow = 4,
	maxVisible = 5,

	-- the buttons of a dialog (notifier:ask): their size and the space between them
	actionHeight = 22,
	actionMinWidth = 56,
	actionPadding = 12, -- space at each side of a button's text
	actionGap = 4, -- between buttons
	actionsTopGap = 4, -- between the message and the buttons

	-- time (seconds) to grow a popup in and collapse it out, and the title blink when pinned
	tweenTime = 0.3,
	flashTime = 0.5,

	-- the copy button of a popup (see notifier:notify, options.copy): how long it stays lit after a copy (seconds)
	copyFeedbackTime = 1.5,
}
