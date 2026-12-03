# Plan: Identify what reserves the top edge.

- Status: in progress
- Created: 2026-12-02T22:14:58.748Z
- Project: `/home/e/dev/coverlttr`

## Steps

- [x] 1. Identify what reserves the top edge.
- [x] 2. Make resume recheck the monitor layout.
- [ ] 3. Make wake failures visible and test the actual ...

## Plan

The laptop went black because Hyprland had powered the panel off (`DPMS=0`). Forcing it on worked; clearing the monitor config didn’t. I haven’t confirmed why the automatic wake failed.

The top spacing looks like a separate issue. Linux reports all external DisplayPort connectors disconnected, and the generated `monitors.lua` now contains the **undocked** profile, not Xiaomi’s. Earlier, Hyprland reported **73 px of reserved top space** on the laptop panel. The undocked profile adds a 5 px window gap, and Waybar is configured at the bottom, so neither explains those 73 px.

## Plan:

1. **Identify what reserves the top edge.** Compare Hyprland’s live layer list, reserved edges, and effective window gaps before and after unplugging the Xiaomi during suspend. Fix only the layer or stale reservation responsible, and set the undocked top window gap to zero while preserving the bottom bar. **Files:** `~/config/tools/hyprdynamicmonitors/hyprconfigs/undocked.go.tmpl`, plus the layer owner’s config once identified. **Risk:** A global override could break intentional spacing on the docked setup.
2. **Make resume recheck the monitor layout.** Verify whether `hyprdynamicmonitors` misses the unplug event during sleep. If so, have the existing resume path reconcile the live outputs and restore the laptop layout when no external screen is connected. Guard docked profiles against disabling the laptop without a confirmed usable external output. **Files:** `~/config/hypr/hypridle/configuration.conf` and the affected templates under `~/config/tools/hyprdynamicmonitors/hyprconfigs/`. **Risk:** Rechecking too early can briefly select the wrong layout while a dock reconnects; use bounded retries rather than a second suspend handler.
3. **Make wake failures visible and test the actual transitions.** The checked-in wake command already uses the explicit `on` action that worked manually. Trace whether the running daemon executes it and whether DPMS stays on; add targeted logging or a bounded retry only where the trace shows a failure. Extend regression coverage and verify idle wake, lid wake, and suspend → unplug → resume → reconnect. Pass criteria: **panel wakes without input, no top spacing undocked, bottom bar stays put, Xiaomi layout returns when reconnected.** **Files:** `~/config/scripts/power/tests/hypridle.test.mjs` and `~/config/README.md`, plus the wake hook if needed. **Risk:** A passing config test alone won’t catch an event missed during real suspend.

No changes made.
