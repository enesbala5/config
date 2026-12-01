# Plan: Delegate the archive and pointer inventory.

- Status: complete
- Created: 2026-12-01T13:59:34.810Z
- Project: `/home/e/config`

## Steps

- [x] 1. Delegate the archive and pointer inventory.
- [x] 2. Handle the evidence and routing directly.
- [x] 3. Before retiring.

## Plan

Plan:
1. **Delegate the archive and pointer inventory.** Once execution is enabled, have one subagent copy `misc/skills/popups/{SKILL.md,evals/evals.json}` verbatim into `misc/guides/conversion/misc/sources/popups/` and update the two guide source indexes. Have another independently check live references and map the six eval cases to the new routing. Keep the second task read-only so the agents don’t edit overlapping files.
2. **Handle the evidence and routing directly.** Extract or enrich lessons in `misc/guides/conversion/{page-conversion,experiments}/` and update their indexes. Update `misc/skills/conversion/SKILL.md` and `misc/modules/conversion/{AGENTS.md,README.md,rules/design/README.md,rules/verification/README.md}`; add `intents/popups/README.md` and `CONSUMED-LESSONS.yml` under the module. Keep `conversion` manual-only and preserve the boundaries with form audits, lifecycle plans, and read-only test reviews.
3. **Verify before retiring.** Delegate the eval walkthrough and archive comparison; review the diff and run both verifiers. Update the live note in `misc/guides/marketing/README.md` without changing historical archives. Leave `/home/e/config/misc/skills/popups/` in place until you explicitly confirm deletion of that exact path.

Plan approved; no files changed. Switch out of read-only Plan mode to start execution.
