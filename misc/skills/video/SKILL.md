---
name: video
description: Route video requests such as product demos, ads, UGC, explainers, and storyboards. Make a new video plan, study a supplied clip or link, revise or continue a project, or verify a cut or its readiness without editing it.
---

# Video

Choose one intent and open its entry file. Resolve `<config>` to the verified
config checkout that owns this skill, using the canonical router location or
the checkout path supplied with the request. If it cannot be located, ask for it.

| The user wants to… | Intent | Read |
| --- | --- | --- |
| Start a new video, brief, or storyboard | **make** | `<config>/misc/modules/video/intents/make/README.md` |
| Study, match the style of, or break down a reference video | **study** | `<config>/misc/modules/video/intents/study/README.md` |
| Change, fix, restyle, or continue an existing video project | **revise** | `<config>/misc/modules/video/intents/revise/README.md` |
| Check or audit a project, readiness, or check errors without making fixes | **verify** | `<config>/misc/modules/video/intents/verify/README.md` |

A video file or link supplied on its own defaults to **study**. If the user
explicitly requests a new video or a change to an existing one, use that intent
instead. If the intent is still ambiguous, ask which outcome the user wants.
