# Plan: Flag uncommitted changes before creating or reu...

- Status: complete
- Created: 2026-12-06T13:07:54.955Z
- Project: `/home/e/config`

## Steps

- [x] 1. Flag uncommitted changes before creating or reu...
- [x] 2. Pause when the task is based on the main checkout.
- [x] 3. Updated instructions

## Plan

Plan:

1. **Flag uncommitted changes before creating or reusing a worktree.** In `misc/skills/multitask/intents/setup/README.md`, make the existing status check explicitly cover staged, unstaged, and untracked changes in the main checkout. If it’s dirty, tell the user which commit the worktree will start from and that it won’t include those changes. Keep the existing ignored `.env*` copy step separate, and don’t print file contents or secrets.
2. **Pause when the task is based on the main checkout.** Ask whether to wait for the user to commit or proceed from the committed base. If they commit, re-resolve the base before starting. For an explicitly selected PR or other branch, flag the excluded changes without blocking unless the task depends on them. This avoids needless interruptions while preventing rework. Never automatically stash, commit, copy source changes, or reset either checkout.
3. **Verify the updated instructions** against a clean checkout, staged/unstaged/untracked changes, a user commit while paused, and an exact-head PR. Check that the warning comes before work begins and that the main checkout stays untouched.

Only file to modify: `misc/skills/multitask/intents/setup/README.md`. No changes made.
