# seo workspace

SEO audits, keyword and competitor research, local SEO and link prospecting

Evidence lives in `<config>/misc/guides/seo/`. The rules here derive from those lessons; the
lessons themselves stay unchanged. Read `<config>/misc/modules/seo/AGENTS.md` first for the
hard gates.

Router: `<config>/misc/skills/seo/SKILL.md`.

## Intents

- **audit** — `<config>/misc/modules/seo/intents/audit/README.md`
- **keywords** — `<config>/misc/modules/seo/intents/keywords/README.md`
- **clustering** — `<config>/misc/modules/seo/intents/clustering/README.md`
- **competitor** — `<config>/misc/modules/seo/intents/competitor/README.md`
- **landscape** — `<config>/misc/modules/seo/intents/landscape/README.md`
- **local** — `<config>/misc/modules/seo/intents/local/README.md`
- **links** — `<config>/misc/modules/seo/intents/links/README.md`

## Layers in use

- `rules/` — rule sets mirroring the guide buckets; 27 lessons back rules on evidence,
  credit discipline, reporting honesty and local/competitor inference.
- `skills/` — shared workers: `seo-report` is the single report contract every intent
  delivers through, `seo-fundamentals` holds the tool-agnostic technical checklist.

## Providers

`<config>/misc/modules/seo/providers/README.md` declares external backends — what they supply, how they are
reached and what they cost. "No external providers" is a valid declaration.

## Rules

Rules live in `<config>/misc/modules/seo/rules/README.md`. Each rule states what must be
true and points to lesson evidence; it never copies lesson text.

## Records

This shared workspace holds no per-project state. Drafts, decisions and reviews live in `<repo>/misc/seo/` in the working repository, so projects from different repositories never mix. Name that path; never link across roots.

## Lesson consumption

`<config>/misc/modules/seo/CONSUMED-LESSONS.yml` logs each lesson that materially informed a
module change, with its repository-relative path and consumption date. Append a
new event each time; this is not a log of lessons merely read.

## Findings

`<config>/misc/modules/seo/LEARNINGS.md` holds conclusions from real work with a status.
Guide lessons do not change when a finding is verified.

## Not yet needed

- `pipeline/` — add only if the seven intents become one ordered pipeline with named stages.
- `projects/` — add only if the module needs per-target records; today records live in `<repo>/misc/seo/`.
- `references/` — add only when a sample report is needed; the report worker owns its template.
