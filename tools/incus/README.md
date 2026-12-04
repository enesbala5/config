# Incus guest sync

Hermes (`hermes-agent`) and OpenHands (`byok-agent`) pick up skills and MCP
servers from this repo when the VM starts, or when the matching `push-*`
command runs. `push-files.sh` only adds and overwrites. Skill and MCP sync
record what they wrote and delete those names when they disappear from the
repo. Anything they never recorded stays.

The scripts use the local `incus` client. They do not SSH.

## Skills

| Guest | Sources | Destination |
| --- | --- | --- |
| OpenHands | `misc/skills` | `/root/.agents/skills` |
| Hermes | `misc/skills` and `tools/hermes-skills` | `/root/.hermes/shared-skills` |

Hermes still receives a copy in `shared-skills` (`skills.external_dirs`). This
repo does not point Hermes at a cached git worktree. Profile skill directories
(`~/.hermes/skills`, `profiles/<name>/skills`) are not scanned.

A skill is a top-level directory that contains `SKILL.md`. The guest file
`<dest>/.config-origin` lists the names last pushed. The next sync deletes a
listed name that is no longer in the sources. Other directories stay.

The first sync has no origin file yet, so every skill directory already in
that destination is treated as previously pushed. That clears leftovers from
the old additive copy. Before that first run, put any guest-local name that
lives in the same directory into `<dest>/.config-origin-keep`, one name per
line. After the origin file exists, a new unlisted directory is left alone
without a keep entry.

Loose files are not pruned. OpenHands rules are loose `*.md` files in the
skills directory, so skill prune does not remove them.

```bash
tools/incus/agent-vm-manage.sh push-skills
tools/incus/hermes-vm-manage.sh push-skills
```

`start` runs the same sync.

## MCP servers

Both guests consume `misc/mcp/mcp.json`. `scripts/utilities/mcp-sync.mjs` is
unchanged and still updates only pi, Cursor, and Zed.

Synced servers are enabled remote URLs. The sync skips:

- stdio `command` entries (they point at host binaries)
- `localhost` / `127.0.0.1` URLs
- `enabled: false`
- `playwright` and `helium-browser`

Those two names stay owned by `configure-browser-mcp.sh`, which registers the
host browser daemon at `http://10.0.100.1:8931/mcp`. Catalog sync must not
replace that HTTP entry with the host stdio command from `mcp.json`.

`${VAR}` is expanded from `MCP_SECRETS` (default `/run/agenix/mcp-secrets.json`)
and, when the same name is set, from the host environment. The resolved value
is written only into the guest config, mode `0600`. A server whose secret is
missing is not written. If it was synced before, the previous guest entry is
left in place. The catalog file in git keeps the placeholders.

| Guest | Config | Origin list |
| --- | --- | --- |
| Hermes | `/root/.hermes/config.yaml` `mcp_servers` | `/root/.hermes/.config-mcp-origin` |
| OpenHands | `/root/.openhands/mcp.json` `mcpServers` | `/root/.openhands/.config-mcp-origin` |

Names on the origin list that leave the managed set are deleted. Servers never
listed there (hand-configured in the guest) stay. The first MCP sync does not
treat existing servers as managed. Hermes profile `config.yaml` files are not
edited. OAuth-only URLs are registered as URLs; a guest may not be able to
finish a browser login.

`start` refreshes skills, then the browser MCP entry, then the catalog, so
the browser entry is already present when catalog sync merges.

```bash
tools/incus/agent-vm-manage.sh push-mcps
tools/incus/hermes-vm-manage.sh push-mcps
```

## Rules

OpenHands `push-rules` copies `misc/rules/**/*.md` and `*.mdc` into
`/root/.agents/skills/<name>.md`. That copy is additive: deleting a rule in
the repo does not remove the guest file. Hermes has no rules sync.

## Verify

Unit tests, from this repo:

```bash
node --test tools/incus/utils/tests/sync-managed-skills.test.mjs \
  tools/incus/utils/tests/sync-managed-mcp.test.mjs
nix shell --impure --expr 'with import <nixpkgs> {}; python3.withPackages (ps: [ ps.pyyaml ])' \
  --command python3 -m unittest tools/incus/utils/tests/guest_mcp_test.py
```

On the machine that runs Incus, after `push-skills` / `push-mcps`:

```bash
incus exec byok-agent -- cat /root/.agents/skills/.config-origin
incus exec hermes-agent -- cat /root/.hermes/shared-skills/.config-origin
incus exec byok-agent -- python3 -c 'import json; print("\n".join(sorted(json.load(open("/root/.openhands/mcp.json"))["mcpServers"])))'
incus exec hermes-agent -- python3 -c 'import yaml; print("\n".join(sorted((yaml.safe_load(open("/root/.hermes/config.yaml")) or {}).get("mcp_servers") or {})))'
incus exec hermes-agent -- python3 -c 'import yaml; d=yaml.safe_load(open("/root/.hermes/config.yaml")) or {}; print(d.get("skills", {}).get("external_dirs")); print(d.get("browser")); print((d.get("agent") or {}).get("disabled_toolsets"))'
```

The last command confirms Hermes still lists `shared-skills` and that browser
settings from `configure-browser-mcp.sh` are intact. Server names are safe to
print. Do not print the config bodies; they contain expanded tokens.

Remove one skill directory from `misc/skills` and one remote server from
`misc/mcp/mcp.json` on a branch, sync again, and confirm those names disappear
from the guest while a hand-added server and a keep-listed skill remain.
