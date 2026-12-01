---
name: seo-report
description: Write and save one self-contained HTML report for any finished SEO research run. Read whenever an audit, keyword, competitor, landscape, local or link run reaches delivery, or when the user asks for a report or check-in.
---

# SEO report

The single delivery contract for this module. Research intents own the findings;
this worker owns the HTML, the save call and the short chat reply. Gates stay in
the workspace `AGENTS.md`. Provider calls are listed in
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`.

## Before you write

1. Call `list_reports` for the project. If a report covers the same subject for the
   same period, replace it by passing its `reportId` to `save_report`. A new month,
   competitor or skill is a new report; never save a near-duplicate.
2. Titles are unique within a project. Either replace the existing `reportId` or
   change the title to name the new subject or period.
3. To revise, work from the summary. `get_report` returns HTML only with
   `includeHtml: true`; an 80 KB report is roughly 20,000 tokens and may truncate.
   Fetch HTML only to edit a specific passage.
4. A project template applies only when the user names it or asks for the kind of
   report its name describes. Use `list_report_templates`, pass its `templateId`,
   and let its sections, audience and tone replace the skill's output format —
   never the HTML constraints.

## Writing rules

- A recommendation is a heading and short bullets: Problem (what is true, with
  evidence), Change (the step and how it fixes it), Expected effect (what improves,
  why the business cares, and the scale and uncertainty). Use a producing intent's
  format when it specifies one, such as Do this / Why bullets.
- Write notes, not essays. No paragraph past two sentences; a verdict, snapshot or
  market read is one fact per bullet. Make the reasoning visible with numbers and
  named pages; distinguish measured outcomes, estimates and hypotheses.
- Plain language: gloss canonical, meta description, crawler, 301 and structured data
  on first use. No drama, exclamation points or filler.
- One report, one spine. Lead with the verdict and its business implication; if the
  research establishes no worthwhile action, say so. Print every chart value in text.
- Missing metric → `unknown` plus a `.note` saying why. Never invent a number.

## Title, summary and closing section

- `title`: type or subject plus full date under 120 characters, `MMM D, YYYY`,
  never generic "SEO Report". Omit the website when the report is about the project's
  own site; include the bare hostname for another site. Use the same title in
  `save_report`, `<title>` and `<h1>`.
- `summary`: markdown under 2,500 characters — verdict, leading recommendation and
  expected benefit (or why no action is established), then key evidence. Write it
  for a reader who never opens the HTML.
- Every report ends with an `h2` id `how-this-report-was-made`. Its fixed first line
  names the producing skill and links its docs URL exactly as that intent specifies;
  then state which tools reported what and what was verified by hand. A "What to do
  next" section, when present, sits immediately before it.

## HTML constraints

- One self-contained document: doctype, `<html>`, `<head>`, `<title>`, one inline
  `<style>`. No external fonts, scripts, images, CDN resources or `fetch`.
- Every external link gets `target="_blank" rel="noopener"`; in-page anchors do not.
- No `<script>`; charts are inline SVG or CSS bars with real labels and a `viewBox`.
- Aim under 80 KB (hard cap 500,000 bytes); finish the whole document ending in
  `</html>`. No backticks and no `${` anywhere in the HTML.
- A template may change only `--accent`, the byline and the footer. CSS otherwise
  stays as shipped.

## Sharing and after you save

New reports are private. Publish only when the user explicitly asks for public
sharing; then call `set_report_sharing` with the `projectId` and returned `reportId`
and `public: true`, and return `shareUrl`. If it fails or is unavailable, keep the
app `url` and say public sharing did not happen. Never present the app URL as public.

`save_report` returns `{ reportId, url, htmlBytes }`. Reply with at most three short
bullets — verdict, leading recommendation and benefit, and anything the user must
act on — then the link on its own line: `Read the full report: <url>`. No account of
the run, no reviewer notes, no report body in chat. If the save fails, fix the named
limit and save again rather than pasting the report.

## Docs URLs by producing skill

The closing section links `https://openseo.so/docs/skills/<slug>` using the exact
slug below; the visible text names the OpenSEO skill in full.

| `skill:` value | Slug | Link text |
| --- | --- | --- |
| `seo-audit` | `seo-audit` | OpenSEO SEO Audit skill |
| `keyword-research` | `keyword-research` | OpenSEO Keyword Research skill |
| `keyword-clustering` | `keyword-clustering` | OpenSEO Keyword Clustering skill |
| `competitor-analysis` | `competitor-analysis` | OpenSEO Competitor Analysis skill |
| `competitive-landscape` | `competitive-landscape` | OpenSEO Competitive Landscape skill |
| `local-seo` | `local-seo` | OpenSEO Local SEO skill |
| `link-prospecting` | `link-prospecting` | OpenSEO Link Prospecting skill |

## What to read

| The request | Read |
| --- | --- |
| The HTML starter, CSS and report primitives | [template](references/template.md) |
| Section order and report-specific format | The intent that ran, in its sequence and handoff |
