# Intent: competitor

Owns a deep analysis of one named competitor. Finding the market leaders first
belongs to `landscape`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/evidence.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, competitor domain, the user's domain when comparing, optional
topic/category/location/language.

## Sequence

1. `get_project_context` to see what is already known; save the named competitor if
   none are listed, asking or inferring from `find_serp_competitors` and confirming.
   Check the research log before spending.
2. `get_domain_overview` for the competitor, and for the user's domain when comparing;
   use Search Console as the first-party baseline when connected.
3. `get_ranked_keywords` for the competitor with relevance filters; compare to the user's
   domain/page or use a light `get_serp_results` check for shared terms.
4. For local competitors, use `search_local_businesses` and `get_local_serp_results`
   around the business location before drawing local-pack conclusions.
5. Validate search overlap with `find_serp_competitors` when the named domain was supplied
   by the user and its overlap is unclear.
6. Group keywords into themes, check `get_backlinks_overview` when authority may explain
   rankings, and inspect important head-to-head SERPs.
7. Produce what they do well, where they are vulnerable, which pages/keywords to pursue
   and what not to copy. Write back a competitor note and research-log entry, then
   deliver through the `seo-report` worker with `skill: "competitor-analysis"`.

## Gates

- Page and content-type claims need SERP or page evidence, not keyword rows alone.
- Local-pack conclusions need local tools, not national organic metrics.

## Rules applied

`<config>/misc/modules/seo/rules/evidence.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/competitors/`.

## Handoff

- On success → done; suggest `clustering` or `keywords` for the openings found.
- If the user's domain is unavailable → frame as competitor-only.

## Never

- Treat all competitor keywords as desirable or recommend copying their content.
- Overstate estimated traffic as measured visits.
