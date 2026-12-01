# Intent: landscape

Owns a market-level read across several competitors: who is winning, what content
works, and where the openings are. A single domain in depth belongs to `competitor`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/evidence.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, a topic, seed keywords, market/category or the user's domain; optional
known competitors and location/language.

## Sequence

1. `get_project_context`; saved competitors are the starting roster. Add confirmed ones
   and remove entries that proved irrelevant (leave user-added rows alone). Check the
   research log before spending.
2. Define 5-10 representative queries with mixed intent, including local queries for
   local markets. Use `research_keywords` if none were supplied.
3. Validate demand and difficulty with `get_keyword_metrics`, and find recurring domains
   at scale with `find_serp_competitors`.
4. For local markets, call `search_local_businesses` and `get_local_serp_results` at the
   priority locations before naming winners.
5. Inspect live SERP composition with `get_serp_results` (at most 10 queries per call).
6. Group recurring domains by type, run `get_domain_overview` for the top 3-5, then
   `get_ranked_keywords` for direct competitors and relevant publishers; add backlink
   evidence when it explains a win.
7. Synthesize content patterns, SERP formats, local-pack signals and underserved angles.
   Write back competitors and a research-log entry, then deliver through the `seo-report`
   worker with `skill: "competitive-landscape"`.

## Gates

- Domain types are labelled; a publisher is not assumed to be a product competitor.
- Provider traffic and keyword counts stay labelled as estimates.

## Rules applied

`<config>/misc/modules/seo/rules/evidence.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/competitors/`.

## Handoff

- On success → done; end with the next workflow: `competitor`, `keywords`, `clustering`
  or a content brief.
- If the query set is small → call the read directional in the report.

## Never

- Count a sparse set of queries as a definitive market map.
- Conflate organic-page winners with Maps/local-pack winners.
