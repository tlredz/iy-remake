-- src/ui/utils/mainFrameDock.luau
-- The main window has three states:
--   "minimized" = only the top bar is visible, on the bottom edge (where it starts)
--   "expanded"  = the whole window is visible, on the bottom edge (reached by a tap while minimized)
--   "top"       = the whole window flush with the top edge (only when it is dragged there)
-- Rules:
--   - a tap on the window while it is minimized expands it, just enough to be fully visible
--   - a click outside the window minimizes it, but only while it is expanded, not kept open, the command bar is not in use,
--     and the character is not moving. A click is a short tap
--   - a finger that came down outside the window and slides SWIPE_OUTSIDE_MIN px (the camera, the thumbstick) minimizes it
--     at once, under the same conditions, except that the character moving does not matter. A press held still does not
--     (not on PC, see hoverToOpen)
--   - mobile: Enter on the command bar minimizes it only if the character was being moved with the analog stick when
--     Enter was pressed (onMobileEnter). PC: Enter always minimizes it (onCommandBarClosed), unless a finger is
--     on the window at that moment (fingerOnWindow): then the window stays as it is
--   - a drag of the window is not stopped by the command bar or by the keep open: it is a slide made on purpose. Those
--     only stop the automatic minimizing (the click outside, the hover, the outside swipe)
--   - anything added with addWindowPart (the mobile IY button) counts as part of the window
--   - Transparent When Minimized (Settings > Interface): the whole window fades to MINIMIZED_TRANSPARENCY while it is
--     minimized, and is opaque in the other states. It is a tween of its own (fadeTo), set at once when the setting changes
--   - a drag of the window is a slide, up or down, of at least SLIDE_MIN px that moves mostly vertically (at least
--     VERTICAL_RATIO times more up or down than sideways). A sideways swipe with a little drift up or down keeps the state:
--       up from minimized   -> expanded (opens it, at the bottom)
--       up from top or bottom -> top
--       down from top or bottom -> expanded, at the bottom, open; unless it is a flick (at least DRAG_DOWN_MIN px, at
--         FLING_SPEED px/s or faster) or it was taken all the way down, to where only its top bar is left: then minimized
--   - mobile: a swipe down on the command list, from the top of the list, minimizes it too (onListSwipeDown). At the top it
--     needs the finger to travel all the way down, to the minimized position; a shorter swipe keeps it open
--   - mobile: opening the window (a tap on it, the command bar, the IY button, quickCapture) while a finger is on the screen
--     outside it (the camera, the thumbstick) turns on an automatic keep open (lockSwipe): the outside swipe, the swipe down
--     on the list do not minimize it (a drag of the window still does). It turns itself off
--     when the command is sent (unlockSwipe), when the window is minimized in any way, or after LOCK_IDLE_TIME seconds
--     without touching the interface (checkLockIdle). Clicks still minimize it. The manual Keep Menu Open is not affected
--   - a window at the top never moves on taps or outside clicks
--   - the window is interactive (onInteractive) only when it is not minimized AND has stopped moving: it turns off
--     the moment it is minimized and turns back on when the animation to expanded / top is complete
--   - on PC (hoverToOpen), exactly like the original IY (Holder.MouseEnter / Holder.MouseLeave):
--       MouseEnter  -> a minimized window expands (0.2s); it also drops a minimize that was waiting for the delay
--       MouseLeave  -> an expanded window minimizes (0.5s) once the pointer has stayed away for HOVER_MINIMIZE_DELAY (1s),
--                      unless the command bar is focused (checked at the leave and again after the delay)
--       command bar loses the focus (Enter, Escape, a click elsewhere) -> the window minimizes, like the original's
--                      Cmdbar.FocusLost. A press on the window (a command in the list) that took the focus away
--                      does not count: then the MouseLeave decides
--     Nothing minimizes on its own while kept open or during a drag; a leave during a drag counts when the drag ends.
--     Outside clicks do not minimize on PC. Without a mouse (touch only) hoverToOpen is off and the mobile rules apply

local robloxServices = require("../../framework/services/rbxServices")
local connectionService = require("../../framework/services/connectionService")
local uiTweens = require("../../framework/services/tweenService")

local TweenService = robloxServices.TweenService
local UserInputService = robloxServices.UserInputService
local RunService = robloxServices.RunService

local MOVE_TIME = 0.32 -- seconds for expand / minimize / snap
local MINIMIZED_TRANSPARENCY = 0.5 -- the GroupTransparency of the window while it is minimized, when the setting is on (0 opaque, 1 invisible)
local TAP_MAX_TIME = 0.1 -- a press this short (or shorter) can be a tap
local TAP_MAX_TRAVEL = 10 -- ...if the pointer barely moved (px)
local DRAG_DOWN_MIN = 30 -- a flick down must move at least this many px to minimize the window (px)
local SLIDE_MIN = 10 -- px a drag must move, up or down, to be a slide. Less is a wobble and keeps the state
local VERTICAL_RATIO = 2 -- a slide counts as up or down only when it moves this many times more vertically than sideways
local MINIMIZE_TOLERANCE = 1 -- px a window at the top may stop short of its minimized position and still minimize (rounding)
local FILL_GAP = 8 -- a window this close to the height of the screen (logical units) fills it: see fillsScreen
local FLING_SPEED = 800 -- px per second, over the last movement (dragService). A flick down this fast and at least DRAG_DOWN_MIN px minimizes the window
local CLICK_MAX_TIME = 0.3 -- an outside press this short (seconds) counts as a click; a held press does not
local SWIPE_OUTSIDE_MIN = 20 -- px a finger that came down outside the window must slide before it minimizes the window
local LOCK_IDLE_TIME = 3 -- seconds without touching the interface before the automatic keep open turns itself off
local MOVING_GRACE = 0.5 -- seconds after the character stopped moving during which it still counts as moving

-- PC hover, the original IY timings
local HOVER_EXPAND_TIME = 0.2 -- seconds for the window to open when the pointer enters it
local HOVER_MINIMIZE_TIME = 0.5 -- seconds for the window to go back to minimized
local HOVER_MINIMIZE_DELAY = 1 -- seconds the pointer must stay away before the window minimizes

local PRESS_TYPES = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

local dock = {}
dock.__index = dock

-- options:
--   frame            the main window (GuiObject)
--   screenGui        the ScreenGui it lives in
--   topBarHeight     height of the top bar (logical units), what stays visible when minimized
--   clampPosition    fn(UDim2) -> UDim2, the window's normal screen clamp (used for X)
--   getScale         fn() -> number, current UI scale
--   onMinimize       fn(), called right before the window starts going away
--   onInteractive    fn(enabled: boolean), called when the window stops / starts accepting interactions (see above).
--                    Called once from dock.new, with false, since the window starts minimized
--   hoverToOpen      true on PC: the pointer over the window expands it, leaving it minimizes it (see the rules above).
--                    Only takes effect when a mouse is connected (UserInputService.MouseEnabled)
--   commandBarInUse  fn() -> boolean, true while the command bar is in use (nothing minimizes the window then)
--   isMoving         fn() -> boolean, true while the character is moving (checked every frame, see MOVING_GRACE)
--   transparentWhenMinimized  boolean, the saved "Transparent When Minimized" setting (see setTransparentWhenMinimized)
function dock.new(options)
	local self = setmetatable({
		frame = options.frame,
		screenGui = options.screenGui,
		topBarHeight = options.topBarHeight,
		clampPosition = options.clampPosition,
		getScale = options.getScale,
		onMinimize = options.onMinimize,
		onInteractive = options.onInteractive,
		-- hover needs a mouse: a touch screen never sends MouseMovement, so there would be no enter and no leave
		hoverToOpen = options.hoverToOpen == true and UserInputService.MouseEnabled,
		commandBarInUse = options.commandBarInUse,
		isMoving = options.isMoving,
		lastMovingAt = -math.huge, -- os.clock() of the last frame in which the character was moving
		transparentWhenMinimized = options.transparentWhenMinimized == true, -- the saved setting (see setTransparentWhenMinimized)
		fade = nil, -- the tween of the window's transparency, while one plays (see fadeTo)

		state = "minimized",
		interactive = nil, -- unknown until the first setInteractive below
		hovering = false, -- the pointer is over the window (from the frame's MouseEnter / MouseLeave)
		hoverRequest = 0, -- counts the pointer's changes of side; a minimize waiting for the delay is dropped by a newer one
		dragging = false, -- a drag of the window is in progress (set by the interface)
		keepOpen = options.keepOpen == true, -- the saved "Keep Menu Open" flag; starting with it on does not expand the window
		windowParts = {},
		tween = nil,
		press = nil,
		touches = {}, -- the fingers that are down right now: InputObject -> its last position
		outsideTouches = {}, -- the fingers that came down outside the window: InputObject -> where they came down
		swipeLocked = false, -- the automatic keep open: swipes do not minimize the window (see lockSwipe)
		lastInteractionAt = -math.huge, -- os.clock() of the last touch on the window or the last text typed (see noteInteraction)
		connections = {},
	}, dock)

	self.frame.Position = self:targetFor("minimized")
	self:fadeTo("minimized")

	table.insert(self.connections, connectionService:Connect(UserInputService.InputBegan, function(input)
		self:onInputBegan(input)
	end))

	table.insert(self.connections, connectionService:Connect(UserInputService.InputEnded, function(input)
		self:onInputEnded(input)
	end))

	table.insert(self.connections, connectionService:Connect(UserInputService.InputChanged, function(input)
		self:onInputChanged(input)
	end))

	-- remembers when the character last moved, so a press or a focus change just after moving still counts as moving
	table.insert(self.connections, connectionService:Connect(RunService.Heartbeat, function()
		if self.isMoving and self.isMoving() then
			self.lastMovingAt = os.clock()
		end

		self:checkLockIdle()
	end))

	self:setInteractive(false)

	if self.hoverToOpen then
		-- the frame is Active, like the original Holder: Roblox reports the pointer coming in and going out
		table.insert(self.connections, connectionService:Connect(self.frame.MouseEnter, function()
			if self.frame.Visible then self:setHovering(true) end
		end))

		table.insert(self.connections, connectionService:Connect(self.frame.MouseLeave, function()
			self:setHovering(false)
		end))
	end

	return self
end

local function pointInside(object: GuiObject, point: Vector3): boolean
	local pos = object.AbsolutePosition
	local size = object.AbsoluteSize

	return point.X >= pos.X and point.X <= pos.X + size.X
		and point.Y >= pos.Y and point.Y <= pos.Y + size.Y
end

-- true when a point (screen px) is over the window or over one of its parts
function dock:isOverWindow(point: Vector3): boolean
	if pointInside(self.frame, point) then
		return true
	end

	for _, part in self.windowParts do
		if pointInside(part, point) then
			return true
		end
	end

	return false
end

-- a GuiObject outside the window whose clicks should count as clicks on the window
function dock:addWindowPart(object: GuiObject)
	table.insert(self.windowParts, object)
end

-- keep open: a click outside does not minimize the window. Turning it on shows a minimized window.
function dock:setKeepOpen(enabled: boolean)
	self.keepOpen = enabled == true

	if self.keepOpen and self.state == "minimized" then
		self:expand()
	end
end

-- shows the window if it is minimized; a window that is already up does not move
function dock:reveal()
	-- the IY button, the prefix key, quickCapture and showiy all come here, even when the window is already up
	self:lockSwipe()

	if self.state == "minimized" then
		self:expand()
	end
end

-- the user opened the window: until the command is sent (unlockSwipe) or the window is minimized, a swipe does not
-- minimize it. Mobile only: on PC the pointer decides, as before
-- the window was opened while a finger was outside it (sliding the camera or the thumbstick, or resting on it): the
-- automatic keep open is on. Opened with no finger outside, the swipes stay as they are
function dock:lockSwipe()
	if self.hoverToOpen then return end
	if not self:fingerOutsideWindow() then return end

	self.swipeLocked = true
	self.lastInteractionAt = os.clock()
end

-- true while a finger is on the screen outside the window
function dock:fingerOutsideWindow(): boolean
	for _, position in self.touches do
		if not self:isOverWindow(position) then
			return true
		end
	end

	return false
end

-- the command was sent (commands calls this through the interface): a swipe can minimize the window again
function dock:unlockSwipe()
	self.swipeLocked = false
end

-- the user is using the interface: a touch on the window (the command list, the search bar, quickCapture...) or text typed
-- in the command bar. Restarts the idle time of the automatic keep open
function dock:noteInteraction()
	self.lastInteractionAt = os.clock()
end

-- the automatic keep open turns itself off once the interface has not been touched for LOCK_IDLE_TIME seconds. A camera
-- swipe outside the window is not a use of the interface. The manual Keep Menu Open (keepOpen) is never changed here
function dock:checkLockIdle()
	if self.swipeLocked and os.clock() - self.lastInteractionAt >= LOCK_IDLE_TIME then
		self.swipeLocked = false
	end
end

-- runs fn once the window has stopped moving (right away if it is not moving)
function dock:onSettled(fn: () -> ())
	local tween = self.tween

	if tween and tween.PlaybackState == Enum.PlaybackState.Playing then
		tween.Completed:Once(fn)
	else
		task.defer(fn)
	end
end

-- the height of the screen in logical units, the same as the offsets
function dock:screenHeight(): number
	return self.screenGui.AbsoluteSize.Y / math.max(self.getScale(), 0.01)
end

-- true when the window is almost as tall as the screen. The top and the bottom edge are then only a few px apart, so
-- going from one to the other is a shake, not a move: the window stays on the bottom edge
function dock:fillsScreen(): boolean
	local gap = self:screenHeight() - self.frame.Size.Y.Offset
	return gap >= 0 and gap <= FILL_GAP
end

-- the Position of the window in a state, keeping its current X
function dock:targetFor(state: string): UDim2
	local x = self.clampPosition(self.frame.Position).X

	if state == "top" and not self:fillsScreen() then
		-- flush with the top of the screen (GuiInset is ignored on purpose)
		return UDim2.new(x.Scale, x.Offset, 0, 0)
	end

	if state ~= "minimized" then
		-- the whole window, sitting on the bottom edge
		return UDim2.new(x.Scale, x.Offset, 1, -self.frame.Size.Y.Offset)
	end

	-- minimized: the window hangs below the bottom edge, leaving only its top bar
	return UDim2.new(x.Scale, x.Offset, 1, -self.topBarHeight)
end

-- used while dragging: X keeps the normal clamp; Y moves freely between the top edge and the
-- minimized position, so the window never jumps to another state while it is being dragged
function dock:clampDrag(pos: UDim2): UDim2
	local x = self.clampPosition(pos).X

	local screenHeight = self:screenHeight()
	local minY = if self:fillsScreen() then screenHeight - self.frame.Size.Y.Offset else 0
	local maxY = math.max(screenHeight - self.topBarHeight, 0)
	local y = math.clamp(pos.Y.Scale * screenHeight + pos.Y.Offset, minY, maxY)

	-- offsets are whole numbers, so a window on the bottom edge is measured from there (as targetFor does): measured
	-- from the top, the rounding would leave a gap of a pixel or two under it
	if self.state == "top" and not self:fillsScreen() then
		return UDim2.new(x.Scale, x.Offset, 0, y)
	end

	return UDim2.new(x.Scale, x.Offset, 1, y - screenHeight)
end

-- true while the character is moving, or stopped moving a moment ago
function dock:wasMovingRecently(): boolean
	return os.clock() - self.lastMovingAt < MOVING_GRACE
end

-- only calls onInteractive when the value changes
function dock:setInteractive(enabled: boolean)
	if self.interactive == enabled then return end
	self.interactive = enabled

	if self.onInteractive then
		self.onInteractive(enabled)
	end
end

function dock:cancel()
	if self.tween then
		self.tween:Cancel()
		self.tween = nil
	end
end

-- the GroupTransparency the window has in a state: MINIMIZED_TRANSPARENCY when it is minimized and the setting is on,
-- and 0 (opaque) otherwise
function dock:transparencyFor(state: string): number
	if state == "minimized" and self.transparentWhenMinimized then
		return MINIMIZED_TRANSPARENCY
	end

	return 0
end

-- fades the window to its transparency in a state. Without info it is set at once. It is a tween of its own, not part of
-- the move, so a change of the setting can replace it without moving the window
function dock:fadeTo(state: string, info: TweenInfo?)
	if self.fade then
		self.fade:Cancel()
		self.fade = nil
	end

	local target = self:transparencyFor(state)

	if info == nil then
		self.frame.GroupTransparency = target
		return
	end

	local fade = TweenService:Create(self.frame, info, { GroupTransparency = target })
	self.fade = fade
	fade:Play()
end

function dock:moveTo(state: string, time: number?, direction: Enum.EasingDirection?)
	-- already heading there: let the current animation finish
	if state == self.state and self.tween and self.tween.PlaybackState == Enum.PlaybackState.Playing then
		return
	end

	local wasMinimized = self.state == "minimized"
	self.state = state
	self:cancel()

	-- coming up from minimized is an opening (a tap, a drag up, a reveal); going down to minimized ends the lock
	if state == "minimized" then
		self.swipeLocked = false
	elseif wasMinimized then
		self:lockSwipe()
	end

	-- going away: no interactions from the very start of the animation
	if state == "minimized" then
		self:setInteractive(false)
	end

	local target = self:targetFor(state)
	local duration = uiTweens:getScale(time or MOVE_TIME)

	if duration <= 0 then
		self.frame.Position = target
		self:fadeTo(state)
		self:setInteractive(state ~= "minimized")
		return
	end

	local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, direction or Enum.EasingDirection.Out)
	self:fadeTo(state, info)
	local tween = TweenService:Create(self.frame, info, { Position = target })
	self.tween = tween

	-- coming up: interactions only come back once the window has fully arrived. A cancelled tween (a drag took over,
	-- or another moveTo) never gets here, the move that replaces it decides
	tween.Completed:Connect(function(playback)
		if playback ~= Enum.PlaybackState.Completed then return end
		if self.tween ~= tween or self.state == "minimized" then return end

		self:setInteractive(true)
	end)

	tween:Play()
end

function dock:expand(time: number?, direction: Enum.EasingDirection?)
	self:moveTo("expanded", time, direction)
end

-- PC hover: the one place that decides an enter or a leave. Only a change of side does anything,
-- so a repeated event does nothing
function dock:setHovering(over: boolean)
	if over == self.hovering then return end
	self.hovering = over

	-- during a drag the drag decides where the window goes, so hover does not expand or minimize it
	if self.dragging then return end

	if over then
		self:onHoverEnter()
	else
		self:onHoverLeave()
	end
end

-- the pointer came into the window: a minimized window opens (0.2s, like the original). Coming in also drops a minimize
-- that is waiting for the delay
function dock:onHoverEnter()
	self.hoverRequest = self.hoverRequest + 1

	if self.state == "minimized" then
		self:expand(HOVER_EXPAND_TIME, Enum.EasingDirection.InOut)
	end
end

-- the pointer left the window: an expanded window minimizes (0.5s) once the pointer has stayed away for
-- HOVER_MINIMIZE_DELAY. If it comes back before that, the request changes and the minimize does not happen
function dock:onHoverLeave()
	self.hoverRequest = self.hoverRequest + 1
	local request = self.hoverRequest

	if not self:canHoverMinimize() then return end

	task.delay(HOVER_MINIMIZE_DELAY, function()
		if request ~= self.hoverRequest or not self:canHoverMinimize() then return end

		self:minimize(HOVER_MINIMIZE_TIME, Enum.EasingDirection.InOut)
	end)
end

-- the hover minimize only happens to an expanded window that is not kept open and has no command bar in use
function dock:canHoverMinimize(): boolean
	return self.state == "expanded" and not self.keepOpen and not self:commandBarBusy()
end

-- PC: the command bar lost the focus (the interface calls this from its FocusLost). Like the original, the window
-- minimizes, so a window opened with the prefix key (the pointer never entered it) does not stay open for good.
-- It waits one frame first: Enter on a correction or a click on a command gives the focus back right away, and then
-- nothing happens. With the pointer over the window, only Enter minimizes: any other loss of focus is most likely a
-- press on the window itself, and there the MouseLeave decides.
function dock:onCommandBarClosed(enteredCommand: boolean)
	if not self.hoverToOpen then return end

	-- a finger on the window means the window is in use: Enter (or any loss of focus) does not minimize it
	if self:fingerOnWindow() then return end

	local request = self.hoverRequest
	task.wait()

	-- a newer enter / leave (or destroy) took over while waiting, or a finger came down on the window meanwhile
	if request ~= self.hoverRequest or self.dragging or not self:canHoverMinimize() then return end
	if self.hovering and not enteredCommand then return end
	if self:fingerOnWindow() then return end

	self:minimize(HOVER_MINIMIZE_TIME, Enum.EasingDirection.InOut)
end

-- Mobile: Enter on the command bar minimizes an expanded window (on PC it is onCommandBarClosed), but only when the
-- character was being moved with the analog stick when Enter was pressed. `isFocused` tells whether the command bar got the focus
-- back after Enter (a correction does that): then nothing minimizes.
function dock:onMobileEnter(isFocused: () -> boolean)
	if self.hoverToOpen then return end

	-- checked right at the press, before the wait, so it is the movement at Enter that counts.
	-- Not walking at Enter: the window stays as it is
	if not self:wasMovingRecently() then return end

	task.wait()

	if self.dragging or isFocused() then return end
	if self.state ~= "expanded" or self.keepOpen then return end

	self:minimize()
end

-- the interface tells the dock when a drag of the window starts and ends. A pointer that left the window during the drag
-- had no effect then, so the leave counts now (onDragEnded may still snap the window to the top, and then nothing happens).
-- A pointer still over the window at the drop does not open or minimize it: the drop has decided that
function dock:setDragging(dragging: boolean)
	local wasDragging = self.dragging
	self.dragging = dragging == true

	-- hover only exists with a mouse. On a touch screen a tap or a drag on the window must not start the PC leave timer,
	-- which minimized an expanded window about a second later
	if wasDragging and not self.dragging and self.hoverToOpen and not self.hovering then
		self:onHoverLeave()
	end
end

-- the saved "Transparent When Minimized" setting changed. The switch is on the window, so the window is expanded then,
-- and the change applies from the next minimize (or at once, when the window is minimized)
function dock:setTransparentWhenMinimized(enabled: boolean)
	self.transparentWhenMinimized = enabled == true
	self:fadeTo(self.state)
end

function dock:minimize(time: number?, direction: Enum.EasingDirection?)
	-- the window is about to go below the screen: whatever is focused inside it has to let go first
	if self.onMinimize then
		self.onMinimize()
	end

	self:moveTo("minimized", time, direction)
end

-- the screen or the UI scale changed: put the window back in the state it is in
function dock:reflow()
	self:cancel()
	self.frame.Position = self:targetFor(self.state)
	self:fadeTo(self.state)
	self:setInteractive(self.state ~= "minimized") -- the window is where it should be now, no animation left to wait for
end

-- puts the window in the minimized state at once (no animation). Used when it is hidden, so the next
-- reveal slides up from the bottom edge like a fresh one
function dock:sleep()
	self:cancel()
	self.state = "minimized"
	self.swipeLocked = false
	self.frame.Position = self:targetFor("minimized")
	self:fadeTo("minimized")
	self:setInteractive(false)
end

-- a drag of the window ended (gesture comes from dragService). A drag is a slide made on purpose, so the command bar and
-- the keep open do not stop it: they only stop the automatic minimizing (see the rules above)
function dock:onDragEnded(gesture)
	if gesture.travel <= TAP_MAX_TRAVEL then
		-- it was not a drag: resume the state it was heading to (a tap may have interrupted an animation)
		self:moveTo(self.state)
		return
	end

	-- a slide only counts when it moves mostly up or down: a sideways swipe that drifts a little up is not a slide up
	local vertical = math.abs(gesture.dy) >= VERTICAL_RATIO * math.abs(gesture.dx)
	local up = vertical and gesture.dy <= -SLIDE_MIN
	local down = vertical and gesture.dy >= SLIDE_MIN

	if self.state == "minimized" then
		-- a slide up opens it, at the bottom. Anything else leaves it minimized
		if up then
			self:moveTo("expanded")
		else
			self:moveTo("minimized")
		end
		return
	end

	-- open, at the top or at the bottom: a slide up moves it to the top
	if up then
		self:moveTo("top")
		return
	end

	-- a slide down minimizes it when it is a flick, or when it was taken all the way down. Otherwise it stays open, at the bottom
	if down and self:isSlideDownMinimize(gesture) then
		self:minimize()
		return
	end

	if down then
		self:moveTo("expanded")
		return
	end

	-- a sideways swipe, or a wobble: the window stays as it is
	self:moveTo(self.state)
end

-- true when a slide down minimizes the window: a flick (at least DRAG_DOWN_MIN px, moving at FLING_SPEED px/s or faster
-- at the release), or a drag that took the window all the way down, to where only its top bar is left on the screen
function dock:isSlideDownMinimize(gesture): boolean
	if gesture.dy >= DRAG_DOWN_MIN and gesture.velocityY >= FLING_SPEED then
		return true
	end

	return self.frame.AbsolutePosition.Y >= self:minimizedTop() - MINIMIZE_TOLERANCE
end

-- the height of the window's top edge when it is minimized, in pixels: only its top bar is on the screen, at the bottom
-- edge. The UI scale is applied to the top bar's size, the same way clampDrag does
function dock:minimizedTop(): number
	local scale = math.max(self.getScale(), 0.01)
	return self.screenGui.AbsoluteSize.Y - self.topBarHeight * scale
end

-- Mobile: a swipe down that started on the command list while the list was at its top. commands calls this when the
-- finger is let go, with the travel of the finger (px). From the bottom edge the window minimizes. At the top it only
-- minimizes when the finger travels all the way down to the minimized position, so a short swipe keeps it open. The
-- command bar in use keeps it open too
function dock:onListSwipeDown(travel: number?)
	if self.hoverToOpen or self.swipeLocked then return end
	if self.state == "minimized" or self:commandBarBusy() then return end

	if self.state == "top" then
		if (travel or 0) >= self:minimizedTop() - MINIMIZE_TOLERANCE then
			self:minimize()
		end
		return
	end

	self:minimize()
end

-- true while the command bar is in use: outside presses and drags down do not minimize the window then
function dock:commandBarBusy(): boolean
	return self.commandBarInUse ~= nil and self.commandBarInUse() == true
end

-- true while a finger is on the window (or one of its parts), whether it came down there or slid onto it
function dock:fingerOnWindow(): boolean
	for _, position in self.touches do
		if self:isOverWindow(position) then
			return true
		end
	end

	return false
end

-- keeps the position of a finger that is down, so fingerOnWindow sees where it is now
function dock:onInputChanged(input)
	if input.UserInputType ~= Enum.UserInputType.Touch then return end
	if self.touches[input] == nil then return end

	self.touches[input] = input.Position

	if self:isOverWindow(input.Position) then
		self:noteInteraction()
	end

	local startPos = self.outsideTouches[input]
	if startPos and (input.Position - startPos).Magnitude >= SWIPE_OUTSIDE_MIN then
		self:onOutsideSwipe()
	end
end

-- a finger that came down outside the window slid far enough: an expanded window minimizes at once, while the finger is
-- still down (the camera and the thumbstick count). Same conditions as a click outside, but the character moving does not
-- matter. Once is enough, so the fingers that came down outside are forgotten
function dock:onOutsideSwipe()
	if self.hoverToOpen or self.dragging or self.swipeLocked then return end
	if self.state ~= "expanded" or self.keepOpen or self:commandBarBusy() then return end

	table.clear(self.outsideTouches)
	self:minimize()
end

function dock:onInputBegan(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		self.touches[input] = input.Position

		if self:isOverWindow(input.Position) then
			self:noteInteraction()
		else
			self.outsideTouches[input] = input.Position
		end
	end

	if not PRESS_TYPES[input.UserInputType] then return end

	self.press = {
		type = input.UserInputType,
		time = os.clock(),
		position = input.Position,
		inside = self:isOverWindow(input.Position),
		-- a press that was already on the screen when the window was still minimized is not a click that closes it
		startedExpanded = self.state == "expanded",
	}
end

-- A press is decided when it ends, so a held press can be told from a click
function dock:onInputEnded(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		self.touches[input] = nil
		self.outsideTouches[input] = nil
	end

	local press = self.press
	if not press or input.UserInputType ~= press.type then return end
	self.press = nil

	local duration = os.clock() - press.time
	local travel = (input.Position - press.position).Magnitude

	if press.inside then
		-- a tap expands a minimized window (and does nothing else)
		if duration <= TAP_MAX_TIME and travel <= TAP_MAX_TRAVEL and self.state == "minimized" then
			self:expand()
		end

		return
	end

	-- a click outside minimizes an expanded window, unless it is kept open; a window at the top stays where it is.
	-- Not on PC: there the pointer leaving the window does it (onHoverLeave), like the original
	local isClick = duration <= CLICK_MAX_TIME and travel <= TAP_MAX_TRAVEL

	if isClick and press.startedExpanded and not self.hoverToOpen and self.state == "expanded" and not self.keepOpen
		and not self:commandBarBusy() and not self:wasMovingRecently() then
		self:minimize()
	end
end

function dock:destroy()
	self:cancel()
	self.hoverRequest = self.hoverRequest + 1 -- a minimize waiting for the hover delay does not run after this

	for _, connection in self.connections do
		connectionService:disconnect(connection)
	end
	table.clear(self.connections)
	table.clear(self.touches)
	table.clear(self.outsideTouches)
end

return dock
