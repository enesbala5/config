# Intent: audit

Owns a site audit or review of a domain, especially when a shareable report is
wanted. A competitor deep dive belongs to `competitor`; keyword discovery to `keywords`.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/evidence.md`,
`<config>/misc/modules/seo/rules/research.md`, the factual inventory at
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the report worker at
`<config>/misc/modules/seo/skills/seo-report/SKILL.md`.

## Inputs

Domain and `projectId` (`list_projects`; `create_project` when none matches).

## Sequence

1. `whoami`, resolve the project, start `run_site_audit`; while it crawls read the
   backlinks/domain overviews, a domain-level ranked-keyword sample, sitemap and navigation.
   Record page families from the sitemap, not just the crawl sample.
2. If the crawl is broken or nearly empty, check redirects, certificate variants and the
   live business before anything else — a dead domain with a successor flips the verdict.
3. For each family that matters, read a best and a worst/typical page. Run the live SERP
   checks for the candidate query clusters now, and re-run the ones deciding the lead.
4. Write `opportunities.md` under `<repo>/misc/seo/` with five to ten rows from at least
   three kinds of opportunity; do any lookup that would flip a row before ranking it.
5. Choose one to three bounded recommendations; put every other row in the report's
   "What else we checked" table with a real reason. Size benefit by mechanism and cluster.
6. Review the draft against the shortlist (a second model if available, otherwise a fresh
   self-review), fix what it finds, then deliver through the `seo-report` worker with
   `skill: "seo-audit"`. Its section order is: Your next SEO move, Recommendations,
   What else we checked, How this report was made.

## Gates

- A ranking claim driving a recommendation has a live check from this run.
- No recommendation to rewrite a page already ranking near the top for its target query.
- The reviewer's objections are answered before saving.

## Rules applied

`<config>/misc/modules/seo/rules/evidence.md` and `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/audit/` and `<config>/misc/guides/seo/cross-cutting/`.

## Handoff

- On success → done; report link in chat, three bullets maximum.
- On a keyword demand gap → `keywords`; on intent mapping → `clustering`.

## Never

- Claim a penalty or indexing exclusion from similar content, a warning or a missing provider row.
- Paste the report body into chat or save into a project that was not asked about.
