# Plan: Make misc/skills/herdr/SKILL.md a thin router.

- Status: complete
- Created: 2026-12-01T12:40:19.195Z
- Project: `/home/e/config`

## Steps

- [x] 1. Make misc/skills/herdr/SKILL.md a thin router.
- [x] 2. Misc/skills/herdr/intents/session-control.md.
- [x] 3. Misc/skills/herdr/intents/add-plugin.md.
- [x] 4. Retire /home/e/config/misc/skills/herdr-add-plu...

## Plan

Plan:
1. **Make `misc/skills/herdr/SKILL.md` a thin router.** Follow `antseed`’s `intents/*.md` pattern with two routes: session control and plugin setup. The plugin workflow is complex enough to keep separate. Preserve explicit Herdr triggers and apply `HERDR_ENV=1` only to session control.
2. **Add `misc/skills/herdr/intents/session-control.md`.** Move the existing CLI guidance and safeguards intact so the split doesn’t change how panes, agents, or remote sessions are handled.
3. **Add `misc/skills/herdr/intents/add-plugin.md`.** Preserve GitHub install, local linking, and rebuild instructions. Fix stale Nix references: `plugins.nix` handles local registration; `default.nix` holds the existing settings symlinks and packages. Keep plugin mutations tied to an explicit request.
4. **Retire `/home/e/config/misc/skills/herdr-add-plugin/SKILL.md` after explicit confirmation.** No other repo references surfaced. Verify both router links, the different environment requirements, and the final diff without installing plugins or touching live Herdr state. No Nix changes are planned.

To proceed, confirm the plan and removal of `/home/e/config/misc/skills/herdr-add-plugin/SKILL.md`.
