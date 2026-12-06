# Plan: Soften the active tab fill by blending the them...

- Status: complete
- Created: 2026-12-05T14:07:08.838Z
- Project: `/home/e/config`

## Steps

- [x] 1. Soften the active tab fill by blending the them...
- [x] 2. Restore the original 6 px corner radius and red...
- [x] 3. Tab tests and Herdr’s mod check, then sync the ...

## Plan

Plan:
1. Soften the active tab fill by blending the theme’s selected color about 65% toward its current strength over the canvas. This keeps the highlight theme-aware; check that it’s still easy to spot in light and dark mode.
2. Restore the original 6 px corner radius and reduce only the icon-to-title gap from 8 px to 5 px. Keep tab padding, height, and status/close spacing unchanged. Check that long titles still truncate.
3. Run the tab tests and Herdr’s mod check, then sync the installed copy and verify the live tab bar. The transparent strip and removed Pi header stay as they are.

Files to modify: `tools/herdr/herdr-t3-worktrees/mods/t3-tabs/main.js` and its installed copy at `~/.config/herdr-app/mods/t3-tabs/main.js`.

No changes made.
