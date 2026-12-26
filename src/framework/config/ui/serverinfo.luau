-- src/framework/config/ui/serverinfo.luau

return {
	window = {
		title = "Server",
		width = 250,
		topBarHeight = 20,
		rowHeight = 17,
		rowGap = 0,
		textInset = 5,
		verticalPadding = 3,
		shownY = 100,
		hiddenY = -500,
		tweenTime = 0.5,
		updateInterval = 1,
	},

	copyButton = {
		width = 20,
		gap = 6,
		iconSize = 11,
		idleTransparency = 0.45,
		feedbackTime = 1.5, -- seconds the icon stays in the primary color after a copy
	},

	textSizes = {
		title = 16,
		section = 11,
		value = 14,
	},
	
	headers = {
		localPlayer = "#player",
		runTime = "#run-time",
		statistics = "#statistics",
	},

	labels = {
		playerId   = "player-id:  ",
		appearance = "appearance: ",
		players    = "players:     ",
		gameId     = "game-id:     ",
		placeId    = "place-id:    ",
		placeName  = "place-name:  ",
	},

	time = {
		hour = "h",
		minute = "m",
		second = "s",
	},

	messages = {
		loading = "LOADING",
		unknownPlace = "Unknown",
		alreadyEnabled = "the info menu is already enabled",
		noClipboard = "this executor doesn't support clipboard",
	},
}