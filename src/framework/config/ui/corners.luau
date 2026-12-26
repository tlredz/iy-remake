-- src/framework/config/ui/corners.luau
-- The rounded corners of the windows and the notifications, so they all look the same.

return {
	-- radius of a corner. The things inside a window (the command bar, the buttons) use 4 to 6, a little less than this
	radius = 8,

	-- a side this close to the edge of the screen counts as touching it (px)
	edgeTolerance = 1,

	-- a side that touches the edge only stops touching it once it is this far (px). Without it, a finger that shakes on
	-- the window makes the corners go round and flat over and over
	edgeRelease = 4,

	-- the space a free window (ui/elements/windowFrame) leaves under its content, so the rows do not cover its bottom corners
	contentInset = 6,

	-- the space a free window keeps from the edges of the screen when it opens (px, see ui/utils/windowFit)
	openMargin = 8,
}
