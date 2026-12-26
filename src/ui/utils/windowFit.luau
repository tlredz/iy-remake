-- src/ui/utils/windowFit.luau
-- Where a window opens, so all of it is on the screen whatever the UI scale is. A window that fits keeps its size and
-- its place, one that would cross an edge is moved in, and one that is bigger than the screen gets smaller (when its
-- content scrolls). Only when it opens: after that it can be dragged anywhere.

local scaleObject = require("./scaleObject")
local config = require("../../framework/config/ui/corners")

local windowFit = {}

-- One axis, in logical units. wanted: where the window would open, or nil for the middle. Returns its start and its size.
-- No Roblox calls here, so it can be checked on its own
function windowFit.axis(size: number, wanted: number?, screen: number, margin: number, canShrink: boolean): (number, number)
	if canShrink then
		size = math.min(size, math.floor(screen - 2 * margin))
	end

	local room = screen - size
	if wanted == nil or room < 2 * margin then
		-- in the middle. A window that is still too big starts at the edge, so its top bar (and its X) can be reached
		return math.max(math.floor(room / 2), 0), size
	end

	return math.clamp(wanted, margin, math.floor(room - margin)), size
end

-- The Position a window opens at. options: { width, height, x, y }. With a height the window can shrink to fit;
-- without one it is as tall as its content (AutomaticSize) and only moves
function windowFit.place(frame: GuiObject, options): UDim2
	local screenGui = frame:FindFirstAncestorWhichIsA("ScreenGui")
	if not screenGui then
		return UDim2.fromOffset(options.x or 0, options.y or 0)
	end

	local scale = math.max(scaleObject:getScale(), 0.01)
	local screen = screenGui.AbsoluteSize / scale
	local margin = config.openMargin / scale

	local hasHeight = options.height ~= nil
	local x, width = windowFit.axis(options.width, options.x, screen.X, margin, true)
	local y, height = windowFit.axis(options.height or frame.AbsoluteSize.Y / scale, options.y, screen.Y, margin, hasHeight)

	frame.Size = UDim2.fromOffset(width, if hasHeight then height else 0)

	return UDim2.fromOffset(x, y)
end

return windowFit
