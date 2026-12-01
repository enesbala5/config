# Intent: links

Owns finding realistic link prospects, contact paths and outreach angles from
SERPs and backlink signals. It drafts outreach; it never sends it.

## Read first

`<config>/misc/modules/seo/AGENTS.md` owns the hard gates. Then
`<config>/misc/modules/seo/rules/links.md`,
`<config>/misc/modules/seo/rules/research.md`,
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`, and the `seo-report` worker.

## Inputs

`projectId`, user domain or target URL, the linkable asset (page, product, study,
tool or topic), optional competitors and market/location/language.

## Sequence

1. `get_project_context`; positioning supplies the reason someone would cite the asset,
   saved competitors supply backlink profiles. Confirm a missing positioning in one
   question and write it back. Check the research log before spending.
2. Build 5-10 prospecting queries from the asset (resources, best tools, alternatives,
   statistics, guide, examples, templates, software, for <audience>) and call
   `get_serp_results` in batches of at most 10 queries.
3. If competitors are provided, inspect their `get_backlinks_overview` first; continue
   without backlink evidence if unavailable. Use local business/SERP tools for local
   partnership prospects.
4. Keep topical editorial pages, articles, directories, resource pages and comparisons;
   drop homepages, login pages, thin affiliate pages and spam.
5. Define an angle per prospect: missing resource, fresher data, useful tool, comparison
   inclusion, expert quote or supporting reference.
6. For the strongest prospects, use available web/search/browser tools for public contact
   discovery; record only what was found, with source URLs.
7. Draft two or three reusable outreach messages. Write back the linkable asset and any
   useful competitor, append a research-log entry, then deliver through the `seo-report`
   worker with `skill: "link-prospecting"`.

## Gates

- Contact details come only from sources that actually returned them, and are attributed
  to those sources, never to the SEO provider.
- No outreach is sent, scheduled or connected by this module.

## Rules applied

`<config>/misc/modules/seo/rules/links.md`, `<config>/misc/modules/seo/rules/research.md`;
evidence in `<config>/misc/guides/seo/links/`.

## Handoff

- On success → done; drafts are handed to the human for sending.
- On a weak linkable asset → ask for a stronger asset or angle before prospecting.

## Never

- Invent emails, handles or contact names, or run mass untargeted outreach.
- Flag direct competitors or likely paid placements as ordinary prospects.
