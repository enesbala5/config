# Copy guide

Evidence for the global `copy` module. Sources are verbatim archives of the six
global skills the module supersedes; lessons are standalone ideas extracted from
them. The module holds rules derived from these lessons, never copies of them.

## Status

Six sources archived verbatim. The first five yielded 58 audited lessons;
`cold-email` adds six lessons in `outreach/`.

## Sources

| Slug | Original | Extracted |
| --- | --- | --- |
| `copywriting` | `misc/skills/copywriting/` | extracted |
| `copy-editing` | `misc/skills/copy-editing/` | extracted |
| `draft-x-posts` | `misc/skills/draft-x-posts/` | extracted |
| `comment-response` | `misc/skills/comment-response/` | extracted |
| `prepare-blog-article` | `misc/skills/prepare-blog-article/` | extracted |
| `cold-email` | `misc/skills/cold-email/` | extracted |

Archives live in [misc/sources/README.md](misc/sources/README.md). No source is
edited or deleted while the guide is in use.

## Lesson conventions

- One idea per file, in one of the canonical buckets below.
- A lesson has a title, a `**Feeds stage:** <bucket>` line, and a short, concrete,
  actionable body with an example or counterexample when the source gives one.
- No `Source:` line and no link back to the archive: lessons are orphaned by design
  so they can be read without the article.
- Enrich an existing lesson rather than duplicating it; update the bucket README
  in the same pass as any write.

## Buckets

- `page-copy/` — web and marketing page copy, awareness inputs, structure, CTA.
- `editing/` — focused editing sweeps, quick passes, content refresh.
- `social/` — X batches and comment replies, voice registers, format bans.
- `longform/` — technical how-to posts, receipts, structure, frontmatter.
- `outreach/` — B2B cold email, subject lines, replies and follow-up sequences.
- `cross-cutting/` — no-fabrication, voice sourcing, ownership, deletion safety.

**Feeds stage** lines name the consuming intent (`write`, `revise`, `social`,
`longform`, `outreach`, `verify`) because the consuming module ships no pipeline layer.

## Consumers

The global `copy` module derives its rules from these lessons: workspace
`misc/modules/copy/`, router `misc/skills/copy/SKILL.md`. Rules point here by
bucket path; this guide never reads the module.
