-- src/framework/config/ui/icons.luau
-- The icon buttons of the top bars and the notifications (see ui/elements/iconButton), so they all look the same.

return {
	-- the button, as tall as a top bar: the area to tap. The icon is smaller, in its center
	buttonSize = 20,

	-- the space between a button and the side of its window: the icons line up with the command bar, away from the corner
	inset = 2,

	-- the icons of a top bar
	iconSize = 14,

	-- the X. Its image has no empty space around the drawing and its lines are thicker, so at the size of the other
	-- icons it looks bigger than them
	closeSize = 9,
	closeInset = 0, -- the X is smaller, so this puts its right side where the other icons have theirs
}
