# OpenHands path-triggered rules

OpenHands does not read `.cursor/rules/*.mdc`, but it does load `.agents/skills/`:
a `.md` file with no `paths:`/`triggers:` frontmatter is loaded in full, always.
That means the Cursor rules under `misc/rules/general/` and `misc/rules/web/` can be
shipped to OpenHands as-is, so this directory holds **only** the rules that need
extra OpenHands-specific path info:

| File | `paths:` |
| --- | --- |
| `component-folder-structure.md` | `frontend/**/*.svelte` |

Everything else is not duplicated here. Their Cursor sources become always-on
OpenHands rules directly, because a file without a trigger is always active:

| Cursor source | OpenHands form |
| --- | --- |
| `general/behavioral-guidelines.mdc` | always-on (source shipped as `behavioral-guidelines.md`) |
| `general/command-environment.mdc` | always-on |
| `general/commit-message.mdc` | always-on |
| `general/ask-before-remote-hosts.mdc` | always-on |
| `general/no-agent-prefixes.mdc` | always-on |
| `general/i-have-adhd.mdc` | always-on |
| `general/worktrees.mdc` | always-on (same text as `misc/agents/AGENTS.md`) |
| `general/principles.mdc` | always-on |
| `web/prefer-undefined-over-null.mdc` | always-on |
| `web/component-folder-structure.mdc` | overridden by `component-folder-structure.md` here |

`alwaysApply` and `globs` are Cursor-only keys. OpenHands ignores unknown
frontmatter keys, so the sources need no rewriting: a rule is scoped only when it
declares `paths:` (or `triggers:`). The `paths:` files here override their
same-named Cursor source at push time.

## Syncing

`tools/incus/agent-vm-manage.sh` pushes every `*.md` and `*.mdc` under
`misc/rules/` recursively to `/root/.agents/skills/` in the agent VM, renaming each
to `<name>.md`. The guest's OpenHands agent server runs as root with `HOME=/root`
(see `nix/nixos/hosts/home-server/modules/incus-ai-agent/default.nix`), so
`~/.agents/skills/` is the user scope that applies to every conversation on that VM.
The copy is additive: deleting a rule here does not remove the guest file.
Hermes does not receive this rules tree. Skill and MCP removal sync is
documented in `tools/incus/README.md`.

Run it after changing a rule:

```bash
tools/incus/agent-vm-manage.sh push-rules
```

A VM `start` runs the same sync. Start a new conversation afterwards so OpenHands
rebuilds its skills catalog; existing conversations keep the rules they already
loaded.

## Adding rules

Add the rule to `misc/rules/` as usual; it is picked up automatically. Only add a
file here when the rule needs an OpenHands `paths:` scope that Cursor's `globs:`
cannot express.
