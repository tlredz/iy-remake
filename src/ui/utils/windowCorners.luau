-- src/ui/utils/windowCorners.luau
-- Rounds the corners of a window, except the ones on an edge of the screen: a side that touches the edge is flat, so
-- no gap shows behind it. Away from the edges the four corners are rounded, on the bottom edge only the top two are, and
-- in a corner of the screen only the opposite one is. It follows the window while it is dragged or animated.
-- For the main window. The free windows are always rounded (see ui/elements/windowFrame).
--
-- The window has to be a CanvasGroup: a UICorner does not cut the children of a Frame, so their square corners would show.

local createService = require("../services/createService")
local connectionService = require("../../framework/services/connectionService")
local config = require("../../framework/config/ui/corners")

local ROUND = UDim.new(0, config.radius)
local FLAT = UDim.new(0, 0)

local PROPERTIES = {
	topLeft = "TopLeftRadius",
	topRight = "TopRightRadius",
	bottomLeft = "BottomLeftRadius",
	bottomRight = "BottomRightRadius",
}

local windowCorners = {}

-- Which corners are rounded. position is the top left of the window, measured from the top left of the screen (px).
-- touching: the sides that were on the edge the last time, updated here. Such a side needs edgeRelease px to leave it
-- No Roblox calls here, so it can be checked on its own
function windowCorners.compute(position, size, screen, touching)
	touching = touching or {}

	local function touches(side: string, distance: number): boolean
		touching[side] = distance <= (if touching[side] then config.edgeRelease else config.edgeTolerance)
		return touching[side]
	end

	local left = touches("left", position.X)
	local top = touches("top", position.Y)
	local right = touches("right", screen.X - position.X - size.X)
	local bottom = touches("bottom", screen.Y - position.Y - size.Y)

	return {
		topLeft = not (top or left),
		topRight = not (top or right),
		bottomLeft = not (bottom or left),
		bottomRight = not (bottom or right),
	}
end

-- Sets the corners that changed. last keeps what each corner has, so it starts as an empty table. An old client has no radius for each corner: then the four stay rounded
function windowCorners.apply(corner: UICorner, rounded, last)
	for name, isRounded in rounded do
		if last[name] == isRounded then continue end
		last[name] = isRounded

		pcall(function()
			(corner :: any)[PROPERTIES[name]] = if isRounded then ROUND else FLAT
		end)
	end
end

function windowCorners.attach(frame: CanvasGroup)
	local corner = createService.new("UICorner", frame, {
		CornerRadius = ROUND,
	})
	local last = {}
	local touching = {}

	local function update()
		local screenGui = frame:FindFirstAncestorWhichIsA("ScreenGui")
		if not screenGui then return end

		local size = frame.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then return end

		windowCorners.apply(corner, windowCorners.compute(frame.AbsolutePosition - screenGui.AbsolutePosition, size, screenGui.AbsoluteSize, touching), last)
	end

	connectionService:Connect(frame:GetPropertyChangedSignal("AbsolutePosition"), update)
	connectionService:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), update)
	connectionService:Connect(frame.AncestryChanged, update)
	update()

	return corner
end

return windowCorners
