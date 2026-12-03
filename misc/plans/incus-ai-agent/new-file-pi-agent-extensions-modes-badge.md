# Plan: New file ~/.pi/agent/extensions/modes/badge-edi...

- Status: draft
- Created: 2026-12-03T17:57:36.363Z
- Project: `/home/e/config`

## Steps

- [ ] 1. New file ~/.pi/agent/extensions/modes/badge-edi...
- [ ] 2. Wire it into modes/index.ts
- [ ] 3. Rename normal → agent in display only
- [ ] 4. Stop duplicating the badge
- [ ] 5. Verify

## Plan

## Findings

Current mode lives in `~/.pi/agent/extensions/modes/index.ts` and is only visible as a footer status (`ctx.ui.setStatus("modes", "⏸ plan")`); `normal` sets it to `undefined`, which is the "none" you see. No core pi change is needed — the input line is replaceable via `ctx.ui.setEditorComponent()` + a `CustomEditor` subclass (same pattern as `examples/extensions/border-status-editor.ts`).

Plan:

1. **New file `~/.pi/agent/extensions/modes/badge-editor.ts`** — `class ModeBadgeEditor extends CustomEditor`.
   - Constructor `(tui, theme, keybindings, getBadge: () => {icon,label,tone} | undefined)`; pass `{ embedWorkingStatus: true }` so the working spinner stays in the top border.
   - `render(width)`: build chip (e.g. `◆ agent `), `bw = visibleWidth(chip)`. Skip chip if `width < bw + 12`. Call `super.render(width - bw)` (text wraps `bw` columns earlier, so nothing overflows), then: append `this.borderColor("─".repeat(bw))` to top border and bottom border (bottom index = `1 + this.renderedVisibleLineCount`), append `bw` spaces to content and autocomplete lines, and prepend the chip to line 1 only. Cursor sits correctly because the marker moves with the text; wrap/cursor geometry unchanged.
   - Override `handleMouse` to shift `x`/`width` by `bw` so click-to-cursor stays aligned.
   - Cache chip string per (mode, theme, executing); expose `invalidate()` + `requestRender` on change.
   - Chip style: `theme.style(...)` with `bg: theme.colors.accent` (purple `#b888e2`), `fg: theme.colors.userMessageBg`, bold — the purple you see on the effort indicator. Plan uses `warning`; ask uses `accent`. Plain-accent text instead of a filled chip is a one-line switch if you prefer it.

2. **Wire it into `modes/index.ts`**: in `session_start`, `const prev = ctx.ui.getEditorComponent()`, then `ctx.ui.setEditorComponent((tui, theme, kb) => new ModeBadgeEditor(tui, theme, kb, currentBadge, () => activeTui = tui))`.

3. **Rename normal → `agent` in display only**: keep internal `"normal"` (persisted `modes-state`, flags) but add `MODE_LABEL = {normal:"agent", plan:"plan", ask:"ask"}`, accept `agent` as an input alias in `/mode` and `--mode`, and update `/mode` list + notifications.

4. **Stop duplicating the badge**: `updateStatus()` no longer sets the mode footer status; keep the `📋 n/m` todo status and the todo widget. Trigger a render on every mode change (`requestRender`).

5. **Verify**: `/mode plan|ask|agent` and Shift+Tab show the chip always; long wrapped message keeps cursor, wrapping, autocomplete and working spinner correct; mouse click in input lands on the right column; narrow terminal hides the chip instead of breaking.

Risks: `handleMouse` offset if I miss a code path; badge width eats ~8 text columns on wrapped lines; other extensions replacing the editor later would override ours (none currently do — `attach-pasted-images`, `ctrl-p-slash`, `rewind` don't touch the editor).

Files modified: `modes/index.ts`, new `modes/badge-editor.ts`. ~30 minutes.

Evaluate?
