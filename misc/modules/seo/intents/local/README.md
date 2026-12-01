# Intent: local

Owns work where visibility depends on a physical location or service area:
Google Business Profile, local pack and Maps grid. National organic work belongs
to `competitor` or `keywords`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/local.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, the business name or a `cid`/`placeId`, a coordinate derived from a
listing, and one to three keywords customers actually search.

## Sequence

1. `get_project_context` and confirm a missing business overview in one question.
   Check the research log before spending.
2. Find the business with `search_local_businesses` (brand name as query, wide radius);
   collect its `cid`, coordinate and chain locations from that one call.
3. Run `get_local_serp_results` for the main keyword near the coordinate; record the
   top 3-5 competitors' identifiers and the user's own row.
4. Compare category, additional categories, review count, hours, photo count and claimed
   status; use `get_business_profile` only for missing fields. Check each listing's
   website link deep-links to the location page.
5. Call `get_business_reviews` for the user and the strongest competitor; retry a
   `processing` response with its `taskId` after 30-60 seconds.
6. Run `get_local_rank_grid` (3x3 by default) and read each gap against that point's
   `resultsCount`. Add Q&A and posts only when the basics are already competitive.
7. Prioritize category and claim problems above posting cadence. Write back local
   competitors and a research-log entry, then deliver through the `seo-report` worker
   with `skill: "local-seo"`.

## Multi-location

Five or fewer locations: deep-dive them all. More than five: show the snapshot table,
then ask which one to three locations to deep-dive, recommending the weakest profile
in the densest market.

## Gates

- The coordinate is confirmed against the storefront before grid spend.
- Every grid point is disclosed as a paid SERP call before a 5x5 or multi-keyword run.

## Rules applied

`<config>/misc/modules/seo/rules/local.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/local/`.

## Handoff

- On success → done; on-page and website-link defects go to `audit`.

## Never

- Match businesses by name alone, or infer Maps strength from national organic metrics.
- Recommend review gating, fake reviews or keyword-stuffed business names.
