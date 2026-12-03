# Plan: In tools/herdr/herdr-t3-worktrees/mods/t3-inbox...

- Status: complete
- Created: 2026-12-03T20:48:52.324Z
- Project: `/home/e/config`

## Steps

- [x] 1. In tools/herdr/herdr-t3-worktrees/mods/t3-inbox...
- [x] 2. In tools/herdr/herdr-t3-worktrees/mods/t3-inbox...
- [x] 3. Inbox and Spaces tests, then compare prompt-lib...

## Plan

Plan:
1. In `tools/herdr/herdr-t3-worktrees/mods/t3-inbox/main.js`, make fallback initials match the primary Spaces sidebar: use the space color for the letter and the same subtle (~6% opacity) tint for the background. Match the full Spaces palette so colors stay consistent. Keep project images, badge sizes, and filter behavior unchanged.
2. In `tools/herdr/herdr-t3-worktrees/mods/t3-inbox/check-inbox.cjs`, test the tinted fallback in an Inbox card and the space filter, and retain the existing artwork test. Check that the smaller initials remain legible and that the filter’s selection checkmark is unaffected.
3. Run the Inbox and Spaces tests, then compare `prompt-library` in both sidebar modes and confirm `coverlttr` still shows its artwork. No changes to the primary sidebar are planned.

