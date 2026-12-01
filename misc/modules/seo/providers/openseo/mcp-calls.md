# OpenSEO MCP call inventory

Facts about the tools: names, arguments, what they return and their cost
behaviour. When to call them, what needs confirmation and how to report results
are owned by the module's `AGENTS.md` and intent files, not by this reference.

## Connection and project

| Tool | Arguments and return |
| --- | --- |
| `whoami` | Connection and credit balance; call before spending. |
| `list_projects`, `create_project` | Resolve or create the `projectId` a task works in. |
| `get_project_context` | Business overview, current goal, markets, key pages, saved competitors, templates, writing preferences. Free read. |
| `update_project_context` | `business_overview`, `current_goal`, `addCompetitors`, `addKeyPages`, `removeCompetitors`; requires confirmation for user-supplied values. |
| `appendResearchLog` | `{ summary: "..." }`; record the verdict at the end of a run. |

## Keywords and SERPs

| Tool | Arguments and return |
| --- | --- |
| `research_keywords` | 1-5 seeds per call; prefer 150 results. With `locationName`, volume, CPC and competition become local while ideas, KD and intent stay national. |
| `search_serp_locations` | Returns `locationName` for a city, county or region seed. |
| `get_keyword_metrics` | Up to 700 known keywords; volume, KD, intent, CPC and monthly trends. |
| `get_ranked_keywords` | Exact keyword, URL, rank, intent, traffic, CPC and SERP-type rows. Filters: `maxRank`, `minSearchVolume`, `excludeBrandTerms`, `resultTypes`, `scope: "exact_url"`. Ranking rows carry `last_updated_time`. |
| `get_search_console_performance` | `minPosition: 5`, `maxPosition: 20`, `minImpressions: 50` filters striking-distance rows (Google sorts by clicks and cannot filter by position). Dimensions `["query","page"]` expose one query sending impressions to several URLs. |
| `get_serp_results` | Live SERP rows; request depth 20, at most 10 queries per call. The `rank` field counts every result block: count organic listings yourself and report "#10 (page 1)" style. |
| `list_saved_keywords`, `save_keywords` | List existing sets and tags; save only with explicit confirmation. Common tags: `topic:`, `intent:`, `page:`. |

## Site, domain and backlinks

| Tool | Arguments and return |
| --- | --- |
| `run_site_audit` | Start a crawl for a domain; `get_audit_status` (wait a minute or two between checks), `get_audit_issues`, `get_audit_pages`. Crawl reads are free; Lighthouse off unless requested. |
| `get_domain_overview` | Estimated organic traffic and keyword count; no single observation date. |
| `get_backlinks_overview` | Backlink and referring-domain profile; can be unavailable for an account. |
| `find_serp_competitors` | Domains competing across a supplied keyword set. |

## Local business

| Tool | Arguments and return |
| --- | --- |
| `search_local_businesses` | Nearby listings; filters `minRating`, `minReviews`, `isClaimed`. A wide-radius brand query returns a chain's categories, ratings, review counts, claimed status, coordinates and `cid` in one call. |
| `get_local_serp_results` | Maps/Local Finder rows near a coordinate; rows carry `cid` and `place_id`. |
| `get_business_profile` | Full profile for one business: hours and rating breakdown. |
| `get_business_reviews` | Reviews with ratings, text and owner replies. A `processing` response returns a `taskId`; call again after 30-60 seconds at no extra cost. |
| `get_local_rank_grid` | Rank at each grid point around a coordinate, with `resultsCount` and `topResult`. 3x3 is nine credited searches; 5x5 only for a genuinely wide service area. |
| `get_google_business_questions` | Q&A on a profile; accepts `cid` or `placeId`. |
| `get_business_updates` | Profile posts with dates. |
| `list_business_categories` | Valid category slugs for `search_local_businesses`. |

## Reports

| Tool | Arguments and return |
| --- | --- |
| `list_reports` | Existing reports for a project; check before saving to avoid a near-duplicate. |
| `list_report_templates` | Full instructions for a named project template. |
| `get_report` | Report summary; HTML only with `includeHtml: true` (large payloads truncate). New reports are private; `shareUrl` is null until sharing is enabled. |
| `save_report` | `projectId`, `title`, `skill`, HTML body; `reportId` to replace a report, `templateId` to follow a project template. Returns `reportId`, `url`, `htmlBytes`. |
| `set_report_sharing` | `projectId`, `reportId`, `public: true|false`; returns `shareUrl` when public sharing succeeds. Hosted OpenSEO only. |
