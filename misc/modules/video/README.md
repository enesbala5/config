# Video

Global workflow for product videos, from brief to storyboard and review.
Start with the `video` skill at `<config>/misc/skills/video/SKILL.md`.

| Intent | Outcome |
| --- | --- |
| [Make](intents/make/README.md) | A brief and storyboard ready for production handoff |
| [Study](intents/study/README.md) | A reference breakdown and transferable decisions |
| [Revise](intents/revise/README.md) | A targeted edit or change plan |
| [Verify](intents/verify/README.md) | Read-only findings and an export readiness verdict |

[Hard gates](AGENTS.md) govern production and export.
[Pipeline](pipeline/README.md) maps decisions to evidence in the [Video guide](../../guides/video/README.md).
[Projects](projects/README.md) defines default records under `<repo>/misc/video/`.
[Providers](providers/README.md) declares external backends.

## Repository handoff

After selecting and reading one global intent, resolve `<repo>` to the working
repository, not the checkout that installed the skill. If
`<repo>/misc/video/README.md` has a **Repository video workflow** section, read
it and follow its entry for the same intent. That entry owns execution, local
tooling, and record paths; don't create a second set of project records or
select another intent. All applicable global and local gates still hold.

Without a declared entry for that intent, follow the global intent and default
records as written. A handoff is not permission to produce, spend, or render:
only proceed beyond planning if the user requests production, the repo supports
it, and the applicable gates are met. **Verify** remains read-only.
