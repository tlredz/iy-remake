-- src/ui/elements/iconButton.luau
-- A button with an icon in its center: an area that is easy to tap around a small icon.

local createService = require("../services/createService")
local assetsService = require("../services/assetsService")
local config = require("../../framework/config/ui/icons")

-- options:
--   slot      its place from the right side, starting at 0
--   iconSize  size of the icon (config.iconSize when it is missing)
--   inset     space at the right of the first slot (config.inset when it is missing)
--   zIndex    ZIndex of the button and the icon
return function(parent: GuiObject, name: string, iconName: string, options)
	options = options or {}

	local size = config.buttonSize
	local iconSize = options.iconSize or config.iconSize
	local offset = (options.inset or config.inset) + (options.slot or 0) * size

	local button = createService.new("TextButton", name, parent, {
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -offset, 0, 0),
		Size = UDim2.fromOffset(size, size),
		Text = "",
		ZIndex = options.zIndex or 1,
	})

	local icon = createService.new("ImageLabel", "Icon", button, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(iconSize, iconSize),
		ZIndex = options.zIndex or 1,
		ThemeTag = {
			ImageColor3 = "Colors.Icons",
		},
	})
	assetsService:loadImage(icon, iconName)

	return button, icon
end
