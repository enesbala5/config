# Intent: clustering

Owns grouping keywords into page-level clusters and assigning each cluster to an
existing URL, a new page or a do-not-target bucket. Discovery belongs to `keywords`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/keywords.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, a keyword list or saved tag, seed topic or target domain; optional
existing URLs/pages.

## Sequence

1. `get_project_context`; key pages are the mapping targets. If none are saved,
   ask for the pages that matter or propose a shortlist and confirm, then write them back.
2. Gather the set: `list_saved_keywords`, `research_keywords`, `get_ranked_keywords`, or
   Search Console `dimensions: ["query","page"]` for real queries and cannibalization.
   Use local SERP tools when proximity decides page mapping.
3. Remove duplicates and off-strategy terms. Build clusters by intent and page type;
   check borderline terms with a small `get_serp_results` batch.
4. Assign each cluster to an existing URL, a proposed new page, or a later bucket.
   Label proposed pages when no URL data was supplied.
5. Report cannibalization only when one query sends impressions to several URLs.
6. Ask before applying cluster tags; write durable key pages and a research-log entry.
   Deliver through the `seo-report` worker with `skill: "keyword-clustering"`.

## Gates

- No lexical-only clustering; SERP intent wins.
- Fewer than 10 usable terms produce a simple map, not invented clusters.

## Rules applied

`<config>/misc/modules/seo/rules/keywords.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/keywords/`.

## Handoff

- On success → done; the page briefs in the report are ready for the `copy` module.
- On missing page data → ask once; do not guess target URLs.

## Never

- Replace tags broadly without explicit confirmation.
- Call two similar words one cluster when their SERPs or buyer stages differ.
