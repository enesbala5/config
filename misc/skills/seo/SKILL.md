---
name: seo
description: Route SEO audit, keyword research, keyword clustering, competitor analysis, competitive landscape, local SEO and link prospecting requests to the seo workspace. Picks one intent, then reads only that intent's entry file under <config>/misc/modules/seo/. Rules, gates, provider contract and records live in the workspace, not here.
disable-model-invocation: true
---

# seo

This skill only picks an intent and the one file to read next. Hard gates,
intent entries and lessons learned from real work live in `<config>/misc/modules/seo/`.
The evidence lives in `<config>/misc/guides/seo/`. Do not restate rules here, copy lesson
content, or invent a parallel process.

Resolve roots from the request, not from this file's directory depth:
`<config>` is the global home root (the verified config checkout). This router is
`<config>/misc/skills/seo/SKILL.md`; the workspace is `<config>/misc/modules/seo/`.
Per-project records live in `<repo>/misc/seo/` in the working repository; name that path,
never link across roots.
Read the hard gates first, always: `<config>/misc/modules/seo/AGENTS.md`.

## Pick one intent

| The user wants | Intent | Read |
| --- | --- | --- |
| an SEO audit or review of a domain, with a shareable report | **audit** | `<config>/misc/modules/seo/intents/audit/README.md` |
| to discover or evaluate keyword opportunities | **keywords** | `<config>/misc/modules/seo/intents/keywords/README.md` |
| to group keywords into page-level clusters or check cannibalization | **clustering** | `<config>/misc/modules/seo/intents/clustering/README.md` |
| a deep analysis of one named competitor | **competitor** | `<config>/misc/modules/seo/intents/competitor/README.md` |
| a market-level read across several competitors | **landscape** | `<config>/misc/modules/seo/intents/landscape/README.md` |
| to fix Google Maps or local-pack visibility for a business | **local** | `<config>/misc/modules/seo/intents/local/README.md` |
| link prospects, contact paths or outreach angles | **links** | `<config>/misc/modules/seo/intents/links/README.md` |

A tool-agnostic technical or on-page review reads the `seo-fundamentals` worker at
`<config>/misc/modules/seo/skills/seo-fundamentals/SKILL.md`; a finished report is always
written through the `seo-report` worker at
`<config>/misc/modules/seo/skills/seo-report/SKILL.md`. The provider call inventory is
`<config>/misc/modules/seo/providers/openseo/mcp-calls.md`.

Ambiguous between two intents → check `<config>/misc/modules/seo/README.md`,
or ask once. Do not load a second intent's file for the same request. Do not
open guide lessons or worker references until the intent file names them.
The router owns intent selection; the workspace owns gates and delivery.

Stop after naming the intent and reading its file. The intent file and
`<config>/misc/modules/seo/AGENTS.md` own the next step, including approval and any changes.
