-- src/ui/utils/windowCorners.luau
-- Rounds the corners of a window, except the ones on an edge of the screen: a side that touches the edge is flat, so
-- no gap shows behind it. Away from the edges the four corners are rounded, on the bottom edge only the top two are, and
-- in a corner of the screen only the opposite one is. It follows the window while it is dragged or animated.
-- For the main window. The free windows are always rounded (see ui/elements/windowFrame).
--
-- The window has to be a CanvasGroup: a UICorner does not cut the children of a Frame, so their square corners would show.
-- An image that fills the window is not cut even then, so it takes a UICorner of its own (the layers of attach).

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

-- layers: the children that fill the window and paint up to its corners (the background image). They get the same corners,
-- from the same calculation, and nothing is written while the corners stay as they are
function windowCorners.attach(frame: CanvasGroup, layers: { GuiObject }?)
	local corners = {}
	local touching = {}

	local function addCorner(object: GuiObject)
		local corner = createService.new("UICorner", object, {
			CornerRadius = ROUND,
		})
		table.insert(corners, { corner = corner, last = {} })
	end

	addCorner(frame)
	for _, layer in layers or {} do
		addCorner(layer)
	end

	local function update()
		local screenGui = frame:FindFirstAncestorWhichIsA("ScreenGui")
		if not screenGui then return end

		local size = frame.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then return end

		local rounded = windowCorners.compute(frame.AbsolutePosition - screenGui.AbsolutePosition, size, screenGui.AbsoluteSize, touching)
		for _, entry in corners do
			windowCorners.apply(entry.corner, rounded, entry.last)
		end
	end

	connectionService:Connect(frame:GetPropertyChangedSignal("AbsolutePosition"), update)
	connectionService:Connect(frame:GetPropertyChangedSignal("AbsoluteSize"), update)
	connectionService:Connect(frame.AncestryChanged, update)
	update()
end

return windowCorners
