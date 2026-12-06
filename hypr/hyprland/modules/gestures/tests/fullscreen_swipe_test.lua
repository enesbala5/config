-- Run from repository root: lua hypr/hyprland/modules/gestures/tests/fullscreen_swipe_test.lua
local gestures, dispatched, toggles, active, events

hl = {
	get_active_window = function() return active end,
	gesture = function(spec) gestures[#gestures + 1] = spec end,
	on = function(event, callback) events[event] = callback end,
	dispatch = function(command)
		dispatched[#dispatched + 1] = command
		toggles[#toggles + 1] = hl.explicit_fullscreen_toggle
		-- A true fullscreen toggle switches maximized (1) to fullscreen (2).
		if command == "fullscreen" then
			active.fullscreen = active.fullscreen == 2 and 0 or 2
			if active.pinned then
				active.pinned, active.pin_fullscreened = false, true
			end
			if active.floating then
				active.at.x, active.at.y = 0, 0
			end
			events["window.fullscreen"](active)
		elseif command == "restore" then
			active.fullscreen = 0
			if active.pin_fullscreened then
				active.pinned, active.pin_fullscreened = true, false
			end
			if active.floating then
				active.at.x, active.at.y = 500, 300 -- compositor recenters floats
			end
			events["window.fullscreen"](active)
		end
	end,
	dsp = {
		window = {
			move = function(opts)
				assert(opts.window == active and opts.window.fullscreen == 0)
				opts.window.at = { x = opts.x, y = opts.y }
				return "move"
			end,
			fullscreen = function() return "fullscreen" end,
			fullscreen_state = function(opts)
				assert(opts.internal == 0 and opts.client == 0 and opts.action == "set")
				return "restore"
			end,
		},
	},
}

local nextID = 0
local function window(fullscreen)
	nextID = nextID + 1
	return { fullscreen = fullscreen or 0, stable_id = nextID }
end

local function reset(win)
	gestures, dispatched, toggles, active, events = {}, {}, {}, win, {}
	hl.explicit_fullscreen_toggle = nil
	dofile("hypr/hyprland/modules/gestures/fullscreen_swipe.lua")
	assert(#gestures == 2)
	assert(gestures[1].fingers == 3 and gestures[2].fingers == 3)
	assert(gestures[1].direction == "up" and gestures[2].direction == "down")
	return gestures[1].action, gestures[2].action
end

local function expect(...)
	local expected = { ... }
	assert(#dispatched == #expected, "unexpected dispatch count: " .. #dispatched)
	for i, command in ipairs(expected) do
		assert(dispatched[i] == command, "unexpected command: " .. tostring(dispatched[i]))
	end
end

local function swipe(action, delta, cancelled)
	action.start()
	action.update({ delta = { y = delta } })
	action.finish({ cancelled = cancelled or false })
end

-- Swipe up enters fullscreen; repeating it is a no-op.
local up, down = reset(window(0))
swipe(up, -50)
expect("fullscreen")
assert(active.fullscreen ~= 0)
assert(toggles[1] == true, "up must flag an entering toggle")
swipe(up, -50)
expect("fullscreen")
assert(#toggles == 1, "no-op swipe must not flag a toggle")

-- Swipe down restores both maximized and fullscreen windows; repeating it is a no-op.
for _, mode in ipairs({ 1, 2 }) do
	up, down = reset(window(mode))
	swipe(down, 50)
	assert(active.fullscreen == 0, "down must restore window from mode " .. mode)
	expect("restore")
	assert(toggles[1] == false, "down must flag a leaving toggle")
	swipe(down, 50)
	expect("restore")
	assert(#toggles == 1, "no-op swipe must not flag a toggle")
end

-- Sub-threshold and cancelled swipes are ignored.
up, down = reset(window(0))
swipe(up, -3)
swipe(up, -50, true)
expect()
assert(active.fullscreen == 0)

-- Motion in the wrong direction never commits.
up, down = reset(window(0))
swipe(up, 50)
swipe(down, -50)
expect()

-- Motion accumulates across events before release.
up, down = reset(window(0))
up.start()
up.update({ delta = { y = -3 } })
up.update({ delta = { y = -3 } })
up.finish({ cancelled = false })
expect("fullscreen")

-- No focused window is safe.
up, down = reset(nil)
swipe(up, -50)
swipe(down, 50)
expect()

local function monitorWithSpecial()
	return {
		id = 1,
		active_special_workspace = { special = true },
		set_special_workspace = function(self, opts)
			assert(next(opts) == nil and active.fullscreen == 2)
			self.active_special_workspace = nil
		end,
	}
end

-- Restore a pinned float to its own position, not to a different float's position.
local pinned, other = window(), window()
pinned.monitor, pinned.workspace = monitorWithSpecial(), { special = false }
pinned.floating, pinned.pinned, pinned.at = true, true, { x = -120, y = 75 }
other.monitor, other.workspace = pinned.monitor, { special = false }
other.floating, other.at = true, { x = 250, y = 100 }
up, down = reset(pinned)
swipe(up, -50)
assert(pinned.fullscreen == 2 and not pinned.pinned and pinned.pin_fullscreened)
assert(pinned.monitor.active_special_workspace == nil, "regular fullscreen must hide the overlay")
active = other
swipe(up, -50)
active = pinned
swipe(down, 50)
assert(pinned.pinned and pinned.at.x == -120 and pinned.at.y == 75)
expect("fullscreen", "fullscreen", "restore", "move")

-- Leaving fullscreen by another route invalidates the previous swipe snapshot.
up, down = reset(pinned)
swipe(up, -50)
hl.dispatch("restore")
hl.dispatch("fullscreen")
swipe(down, 50)
expect("fullscreen", "restore", "fullscreen", "restore")

-- Fullscreen inside a special workspace must keep that workspace visible.
local specialWindow = window()
specialWindow.monitor = monitorWithSpecial()
specialWindow.workspace = specialWindow.monitor.active_special_workspace
up, down = reset(specialWindow)
swipe(up, -50)
assert(specialWindow.fullscreen == 2)
assert(specialWindow.monitor.active_special_workspace == specialWindow.workspace)
expect("fullscreen")

print("fullscreen_swipe: all tests passed")
