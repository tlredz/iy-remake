-- src/ui/elements/windowFrame.luau
-- The frame of a free window (reference, server info, chat logs, part path): it can be dragged anywhere, so its four
-- corners are always rounded. Only this frame paints the background: a child that paints up to a corner would cover the
-- rounding, so the top bar and the body are transparent, and the content stops above the bottom corners (contentInset).

local createService = require("../services/createService")
local themeService = require("../services/themeService")
local config = require("../../framework/config/ui/corners")

return function(name: string, properties): Frame
	local frame = createService.new("Frame", name, properties)
	frame.Active = true
	frame.BorderSizePixel = 0

	createService.new("UICorner", frame, {
		CornerRadius = UDim.new(0, config.radius),
	})
	themeService:addObject(frame, { BackgroundColor3 = "Colors.Background" })

	return frame
end
