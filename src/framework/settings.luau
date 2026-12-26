--!strict
-- src/framework/settings.luau
local settingsData = require("../storage/data/settings")

return {
	applicationName = "Infinite Yield RV",
	isRemakeVersion = true,
	version = require("../version"),
	newVersionMessage = "You're using an old version of Infinite Yield RV",
	
	theme = {
		defaultTheme = "dark",
		selectedTheme = settingsData:register("selectedTheme", "dark")
	},
	
	commands = {
		cmdsRank = {
			maxTimesUsed = 5,
			decreasePerUse = 0.25,
			increasePerUse = 1,
		}
	},
	
	ui = {
		defaultTheme = "Dark",
		-- the DisplayOrder of the ScreenGuis. The highest number there is goes to the buttons of a phone (fly, freecam), so
		-- the window never covers them
		displayOrder = {
			window = (2 ^ 31) - 2,
			touchButtons = (2 ^ 31) - 1,
		},
		scale = {
			minScale = 0.8,
			maxScale = 2.0,
			current = settingsData:register("interface.uiScale", 1)
		},
		-- the saved flag of the Use legacy icons box (Edit Theme), read by ui/services/assetsService
		legacyIconsKey = "interface.legacyIcons",
		-- the saved flag of the Simple Command List box (Settings > Interface), read by ui/components/commands
		simpleListKey = "interface.simpleCommandList",
		commands = {
			padding = 0,
			labelSize = 18, -- 10 rows fill the 180 px of the list (ui/init createMainScroll), with no empty space under them
			textSize = 14,
			rowChars = 35, -- letters of the monospace font that fit a row at this textSize, before the scroll bar
			placeholderText = ">_ command bar"
		},
		window = {
			windowSize = UDim2.fromOffset(250, 220),
			draggable = true
		}
	},
	
	links = require("./config/links"),
	storage = require("./config/storage"),
}