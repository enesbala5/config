# Intent: extend

Add to an existing module. Read only the target module's `AGENTS.md`, `README.md` and the files being changed. Never edit guides.

## Parameters

- `name`, `scope`, `repo` — common parameters; prompt if missing. Use the scope the module was created with.
- `target` — required: what to add (`intent`, `layer`, `stage`, `rule`, `provider`, `skill`, `record-shape`, `gate`, `capability`). If missing, list the options and ask.
- `change` — required: the actual addition. If vague, ask for specifics before editing.

## Recipes

| Target | Change | Cost |
|---|---|---|
| `intent` | Add `intents/<intent>/README.md`, one router row, one `AGENTS.md` pointer | Small |
| `stage` | Add `pipeline/<stage>/README.md`, one row in `pipeline/README.md` | Small |
| `gate` | Add one bullet to the module's `AGENTS.md`; do not duplicate it in intents | Tiny |
| `rule` | Add a file under `rules/`, one index line, with lesson evidence | Small |
| `provider` | Add `providers/<id>/README.md` from `templates/provider-readme.md`, one row in `providers/README.md`; remove the "No external providers" line | Small |
| `skill` | Add `skills/<worker>/SKILL.md` from `templates/worker-skill.md` (frontmatter `name` matches folder), optional `references/`, one row in `skills/README.md`; extend existing folders only | Small |
| `layer` | Add the optional layer's README, wire an index line; move detail out of `AGENTS.md` | Medium |
| `record-shape` | Add the record template under `projects/`, update its index | Small |
| `capability` | Add one row to the capability registry; intents reference the row | Small |

## Rules

- If a lesson materially informs a module change, append an entry to `<workspace>/CONSUMED-LESSONS.yml` with `lesson` (repository-relative path) and `consumed_on` (`YYYY-MM-DD`). Add a new entry on each separate consumption event; do not overwrite history. Do not log lessons merely read or considered. This is distinct from `LEARNINGS.md`, which records findings from real work.
- After any extension, update the **index that owns it**, then run `node scripts/verify-module.js <root> <name> --scope <scope>`.
- A new rule must follow [`../reference/rules-from-lessons.md`](../reference/rules-from-lessons.md) — one enforceable statement with evidence, never copied lesson prose.
- New intent names must appear in the router and in `AGENTS.md`; the verifier checks router rows against intent folders.
- A provider row must link to its folder's README; the verifier checks that link. Keep the doc to supplies, reach and spend — gates belong in `AGENTS.md`.
- The workspace folder set is closed ([anatomy](../reference/module-anatomy.md)). A worker skill goes under `skills/`; output examples go under `references/`; never create a new top-level folder. This is a documentation rule — `verify-module.js` does not enforce it yet.
- Prefer removing structure over adding it. If an extension can be expressed as one index line, do that.
- Flexibility ideas live in [`../reference/flexibility.md`](../reference/flexibility.md) — use it to decide whether a registry, pin or status vocabulary is warranted before adding ad-hoc structure.

## Handoff

On success → `verify` for a structure check, then done. If a router row changed, re-run the `initialize` router handoff to `manage-skill` with the module's resolved scope.
