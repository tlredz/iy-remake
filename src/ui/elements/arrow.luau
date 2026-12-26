-- src/ui/elements/arrow.luau
-- The arrow of a scroll bar button

local createService = require("../services/createService")
local assetsService = require("../services/assetsService")

local ROTATIONS = {
	down = 0,
	left = 90,
	up = 180,
	right = -90,
}

return function(direction: string): ImageLabel
	local arrow = createService.new("ImageLabel", "Arrow", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = ROTATIONS[direction],
		Size = UDim2.fromScale(1, 1),
		ThemeTag = {
			ImageColor3 = "Colors.Icons",
		},
	})
	assetsService:loadImage(arrow, "lucide-chevron-down")

	return arrow
end
