# Plan: Two project icons.

- Status: in progress
- Created: 2026-12-02T15:00:39.440Z
- Project: `/home/e/config`

## Steps

- [x] 1. Two project icons.
- [x] 2. Match by directory, not by host or display name.
- [x] 3. Deploy the map and artwork on the machine runni...
- [ ] 4. Matching and rendering. Both sidebar mods pass `herdr-app check`; 21 tests pass and one pre-existing test is skipped. Live light/dark check pending.

Latest local revision uses 512×512 PNG sources, the original 22 px Spaces and 14 px Inbox card badges, and the same directory map in both views.

## Plan

Plan:
1. **Add the two project icons.** Use Coverlttr’s existing square brand mark and center the official two-tone blue Nix snowflake on a white tile. Check both at the sidebar’s 22 px size and record the artwork sources. **Files:** new `tools/herdr/desktop/project-icons/{coverlttr.svg,nix.svg,README.md}`. **Risk:** fine details may disappear at sidebar size.
2. **Match by directory, not by host or display name.** In the T3 Worktrees Spaces sidebar, map `coverlttr` and `config` using the existing Git repository name, falling back to the space folder’s basename when Git metadata is unavailable. That lets the same rule work across checkout paths and keeps a renamed space recognizable. Leave unknown projects, worktree branch markers, and compact shortcut numbers unchanged. **Files:** `herdr-t3-worktrees/mods/spaces-with-worktrees/main.js`, new `tools/herdr/desktop/project-icons/map.json`. **Risk:** unrelated directories with the same basename will also match, by design.
3. **Deploy the map and artwork on the machine running Herdr Desktop.** Have Home Manager install them alongside the existing layout. The Desktop client will use its local artwork for both local and `home-server` spaces shown in that window; the server needs no icon files. Keep the public gallery mod generic and update the submodule pointer once its revision is available. **Files:** `nix/nixos/modules/home/programs/herdr/desktop.nix`, `tools/herdr/README.md`, and the `herdr-t3-worktrees` pointer. **Risk:** the parent config must not point to a submodule revision other machines can’t fetch.
4. **Verify matching and rendering.** Add regression tests for different host paths, nested folders, renamed spaces, and unknown projects. Run `herdr-app check`, then verify both logos in the Desktop sidebar on light and dark themes, including a remote space if connected. **File:** new `herdr-t3-worktrees/mods/spaces-with-worktrees/check-spaces.cjs`. **Risk:** the mod check alone won’t prove the logos render after Git metadata loads.

**Scope to confirm before execution:** Is it enough for `home-server` spaces to show logos in your Desktop window, or do you also want an icon or glyph when opening the separate Herdr TUI over SSH? No changes made.
