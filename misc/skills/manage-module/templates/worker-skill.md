---
name: {{WORKER}}
description: {{What this worker does, the triggers that make an agent read it, and what it does not own.}}
---

# {{WORKER}}

_{{One line: the job this worker does and the boundary against the router and
other workers.}}_

Gates stay in the workspace `AGENTS.md`. Backend contracts live in
`{{WORKSPACE}}providers/`; point to them instead of restating them. Examples of
possible output live in `{{WORKSPACE}}references/`, not here. Point-in-time
results go in `<repo>/misc/<name>/`, never in the global workspace.

## Cheapest path first

1. _{{What to establish before doing the work; ask if missing.}}_
2. _{{Free or read-only step.}}_
3. _{{What needs an explicit allowance, if anything.}}_
4. _{{Verification before trusting a result.}}_

## What to read

| The request | Read |
| --- | --- |
| _{{case}}_ | [_{{name}}_](references/{{file}}.md) |
