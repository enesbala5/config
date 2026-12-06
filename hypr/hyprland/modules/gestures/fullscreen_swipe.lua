-- Three-finger swipe up enters true fullscreen for the focused window.
-- Swipe down restores the window from fullscreen or maximized.
--
-- These swipes only commit once the fingers have travelled `commit` units in
-- the bound direction, and only when the window is not already in the target
-- state. That keeps repeated swipes in the same direction from toggling back
-- out, and avoids dispatching with no window focused.

local commit = 5
local floatingPositions = {}

local function forgetPosition(window)
	floatingPositions[window.stable_id] = nil
end

hl.on("window.close", forgetPosition)
hl.on("window.fullscreen", function(window)
	if window.fullscreen == 0 then
		forgetPosition(window)
	end
end)

local function directional(wantFullscreen)
	local distance = 0

	return {
		start = function()
			distance = 0
		end,
		update = function(e)
			-- Down is positive. Entering wants up, leaving wants down.
			local delta = wantFullscreen and -e.delta.y or e.delta.y
			if delta > 0 then
				distance = distance + delta
			end
		end,
		finish = function(e)
			local travelled = distance
			distance = 0

			if e.cancelled or travelled < commit then
				return
			end

			local active = hl.get_active_window()
			if not active then
				return
			end

			local fullscreen = (active.fullscreen or 0) ~= 0
			if fullscreen == wantFullscreen then
				return
			end

			-- Mark this as a deliberate toggle so the animation module can
			-- re-enable geometry animations immediately on the way out. Focus
			-- takeovers from the horizontal swipe do not set this, and keep
			-- their flicker-free suppression.
			hl.explicit_fullscreen_toggle = wantFullscreen
			if wantFullscreen then
				local monitor = active.monitor
				if active.floating and monitor then
					-- Hyprland recenters floats on exit, even when it restores their pin.
					local at = active.at
					floatingPositions[active.stable_id] = { x = at.x, y = at.y, monitor = monitor.id }
				end

				hl.dispatch(hl.dsp.window.fullscreen())
				if active.fullscreen == 0 then
					forgetPosition(active)
				elseif monitor and monitor.active_special_workspace and active.workspace and not active.workspace.special then
					-- Close only the overlay on this window's monitor, not its workspace.
					monitor:set_special_workspace({})
				end
			else
				-- Read before the fullscreen event clears the saved position.
				local saved = floatingPositions[active.stable_id]
				-- Toggling true fullscreen on a maximized window would enter it.
				hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, action = "set" }))
				local monitor = active.monitor
				if saved and active.fullscreen == 0 and active.floating and monitor and monitor.id == saved.monitor then
					hl.dispatch(hl.dsp.window.move({ x = saved.x, y = saved.y, window = active }))
				end
			end
		end,
	}
end

hl.gesture({
	fingers = 3,
	direction = "up",
	action = directional(true),
})

hl.gesture({
	fingers = 3,
	direction = "down",
	action = directional(false),
})
