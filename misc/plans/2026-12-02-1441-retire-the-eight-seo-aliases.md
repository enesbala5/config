# Plan: Retire the eight SEO aliases.

- Status: draft
- Created: 2026-12-02T13:41:43.363Z
- Project: `/home/e/config`

## Steps

- [ ] 1. Retire the eight SEO aliases.
- [ ] 2. Move voice under copy as a worker.
- [ ] 3. Fold zernio-social-posting into social.
- [ ] 4. Move track-event to Coverlttr.
- [ ] 5. Before removing anything.

## Plan

**Plan:**

I rechecked all **41 shared skills**. `cold-email`, `popups`, and `herdr-add-plugin` are already folded in. SEO is already a module; only its old entry points remain. Leave `helium-browser` and `playwright` separate, and keep `free-tools` standalone: `marketing` owns strategy, not building tools.

1. **Retire the eight SEO aliases.** Keep `seo` as the sole entry point and add an explicit report-only route to the existing `seo-report` worker, so formatting finished research doesn’t trigger a fresh audit. Update `misc/skills/seo/SKILL.md`, `misc/modules/seo/{AGENTS.md,README.md,intents/report/README.md}`, and `misc/guides/seo/README.md`; preserve the archived originals. Retire `misc/skills/{seo-audit,seo-report,keyword-research,keyword-clustering,competitor-analysis,competitive-landscape,local-seo,link-prospecting}/` after checking callers. **Risk:** `seo` is manual-only; removing the aliases intentionally removes automatic SEO selection and breaks old `/skill:` calls unless migrated.
2. **Move `voice` under `copy` as a worker.** Route humanizing and sample matching through `revise`; add an explicit route for building a profile without a draft. Reuse the same worker for social reply checks. Move `misc/skills/voice/` to `misc/modules/copy/skills/voice/`; update `misc/skills/copy/SKILL.md`, the copy workspace and worker indexes, the relevant intent files, and `providers/README.md` and `references/tool-contracts.md` under the copy workspace. **Risk:** losing the new short-form/X checks or weakening the rule against saving personal profiles without permission.
3. **Fold `zernio-social-posting` into `social`.** Keep delivery and approval rules in the social workspace; put Coverlttr cadence and brand rules in the project’s existing `misc/social/` workspace. Leave Zernio setup where it is. Update `misc/skills/social/SKILL.md`, `misc/modules/social/{README.md,AGENTS.md,intents/deliver/README.md}`, and Coverlttr’s `misc/social/{README.md,rules/delivery.md}` before retiring `misc/skills/zernio-social-posting/`. **Risk:** breaking scheduled callers or applying brand rules to personal accounts; check both before retiring it.
4. **Move `track-event` to Coverlttr.** Move `config/misc/skills/track-event/` to `coverlttr/.agents/skills/track-event/`, preserving its four provider/context routes. It documents Coverlttr’s event pipeline, not a reusable analytics workflow. **Risk:** callers outside the checkout lose discovery. Defer `twenty-mcp`: it also points at Coverlttr, but its Hermes recap can run outside the repo.
5. **Verify before removing anything.** Check router links and known callers, confirm the exact removal paths, then test representative routes without publishing or changing live data. No additional files planned. All four passes would take the shared list **from 41 to 30**.

No files changed. I’d start with **SEO alias cleanup**; which passes do you want to approve?
