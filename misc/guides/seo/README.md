# SEO guide

Evidence for the global `seo` module. Sources are verbatim archives of the nine
global skills the module supersedes; lessons are standalone ideas extracted from
them. The module holds rules derived from these lessons, never copies of them.

## Status

Nine sources archived verbatim. Lessons cover the audit, keyword, competitor,
local, link and reporting workflows plus the cross-cutting gates they share.

## Sources

| Slug | Original | Extracted |
| --- | --- | --- |
| `seo` | `misc/skills/seo/` | extracted |
| `seo-audit` | `misc/skills/seo-audit/` | extracted |
| `seo-report` | `misc/skills/seo-report/` | extracted |
| `keyword-research` | `misc/skills/keyword-research/` | extracted |
| `keyword-clustering` | `misc/skills/keyword-clustering/` | extracted |
| `competitor-analysis` | `misc/skills/competitor-analysis/` | extracted |
| `competitive-landscape` | `misc/skills/competitive-landscape/` | extracted |
| `link-prospecting` | `misc/skills/link-prospecting/` | extracted |
| `local-seo` | `misc/skills/local-seo/` | extracted |

Archives live in the sources index below. No source is edited or deleted while
the guide is in use.

## Lesson conventions

- One idea per file, in one of the canonical buckets below.
- A lesson has a title, a `**Feeds stage:** <bucket>` line, and a short, concrete,
  actionable body with an example or counterexample when the source gives one.
- No `Source:` line and no link back to the archive: lessons are orphaned by design
  so they can be read without the article.
- Enrich an existing lesson rather than duplicating it; update the bucket README
  in the same pass as any write.

## Buckets

- `audit/` — site audit, live ranking checks, shortlisting and benefit sizing.
- `keywords/` — keyword discovery, metrics, clustering and cannibalization.
- `competitors/` — single-competitor analysis and market-level landscape.
- `local/` — Google Business Profile, local pack and rank-grid work.
- `links/` — prospect discovery, contact paths and outreach angles.
- `report/` — report structure, honesty and the shared HTML contract.
- `cross-cutting/` — project context, credit discipline, confirmation and MCP facts.

**Feeds stage** lines name the consuming module intent (`audit`, `keywords`,
`clustering`, `competitor`, `landscape`, `local`, `links`) or `report` for the
shared report worker; the consuming module ships no pipeline layer.

## Consumers

The global `seo` module derives its rules from these lessons: workspace
`misc/modules/seo/`, router `misc/skills/seo/SKILL.md`. Rules point here by
bucket path; this guide never reads the module.
