# Plan: Preserve the source and its evidence.

- Status: complete
- Created: 2026-12-01T14:10:53.136Z
- Project: `/home/e/config`

## Steps

- [x] 1. Preserve the source and its evidence.
- [x] 2. Copy → outreach.
- [x] 3. Routing before retiring the standalone skill.
- [x] 4. Standalone skill only after explicit confirmation.

## Plan

Plan:

1. **Preserve the source and its evidence.** Archive all seven files from `misc/skills/cold-email/` under `misc/guides/copy/misc/sources/cold-email/`, update the source indexes, and extract the reusable guidance into `misc/guides/copy/outreach/`. Preserve the original evals verbatim in the archive. Treat dated benchmarks as context, not promises, and resolve the old eval’s cadence mismatch in the new checks: **3–5 total touches**, not 3–5 follow-ups.

2. **Add `copy → outreach`.** Update `misc/skills/copy/SKILL.md`, `misc/modules/copy/{AGENTS.md,README.md}`, and add `misc/modules/copy/intents/outreach/README.md`. Keep `copy` manual-only. Route cold-email drafts, revisions, and follow-ups to `outreach`; leave warm nurture with `conversion → plan`. Define the draft and review checks in `misc/modules/copy/references/output-contracts.md`, and record the lessons used in `misc/modules/copy/CONSUMED-LESSONS.yml`, which the verifier requires and is currently missing. The workflow drafts; it does not send or schedule.

3. **Verify routing before retiring the standalone skill.** Run the global module verifier and walk through a first touch, a cold-email rewrite, a follow-up sequence, and a warm-nurture request. Update the live pointers in `misc/guides/marketing/README.md` and `misc/guides/marketing/handoffs/hand-off-research-to-downstream-specialists.md`; leave the verbatim `customer-research.md` archive untouched. The main regression risk is losing automatic cold-email discovery: after retirement, users will need to invoke `copy` explicitly.

4. **Remove the standalone skill only after explicit confirmation.** Once the replacement is verified, remove `/home/e/config/misc/skills/cold-email/` only if you confirm that exact path. Check that the live-linked skill list no longer exposes `cold-email` and still exposes `copy`.

No files changed. Waiting for your go-ahead to execute.
