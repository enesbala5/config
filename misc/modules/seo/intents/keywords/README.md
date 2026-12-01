# Intent: keywords

Owns keyword discovery and opportunity evaluation from seed topics, pages or
competitors. Mapping terms to pages belongs to `clustering`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/keywords.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, one or more seeds (topic, product, page, competitor or audience problem),
optional market/location/language.

## Sequence

1. `get_project_context`; confirm a missing business overview or goal with one inline
   question and write it back. Check the research log before spending.
2. If Search Console is connected, pull striking-distance queries
   (`minPosition: 5`, `maxPosition: 20`, `minImpressions: 50`) and hydrate with metrics.
3. If local, resolve `locationName` and use local business/SERP tools for the main
   location and keyword set.
4. Call `research_keywords` (1-5 seeds per call, prefer 150 results), then
   `get_keyword_metrics` for a fixed list; use `get_ranked_keywords` when a domain or page
   is part of the brief.
5. Remove irrelevant, duplicate, branded-only and off-intent terms; check ambiguous
   high-potential SERPs with `get_serp_results`.
6. Prioritize by business fit, intent, difficulty, volume/CPC and a winnable SERP.
   Present a shortlist and a longer table.
7. Ask before `save_keywords`; write durable context and a research-log entry.
   Deliver through the `seo-report` worker with `skill: "keyword-research"`.

## Gates

- No metric is invented; a missing value is `unknown` with a note.
- `save_keywords` only after explicit confirmation.

## Rules applied

`<config>/misc/modules/seo/rules/keywords.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/keywords/`.

## Handoff

- On success → done; suggest `clustering` to map the chosen terms to pages.
- On a thin setup → suggest `seo-project-setup` for the rest of the interview.

## Never

- Chase the largest volume term when intent or business fit is weak.
- Re-buy research already logged within 30 days.
