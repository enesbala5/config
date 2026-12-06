import type { ExtensionUIContext, Theme } from "@earendil-works/pi-coding-agent";
import { matchesKey, replaceControlCharacters, stripTerminalSequences, truncateToWidth, wrapTextWithAnsi } from "@earendil-works/pi-tui";

const PREVIEW_WIDGET = "composer-preview";
export const SHOW_PREVIEW = "ctrl+alt+e";
export const EXPAND_PREVIEW = "ctrl+alt+o";

function previewBox(theme: Theme, width: number, title: string, lines: string[], hint: string): string[] {
	if (width < 5) return [];
	const row = (text: string) => theme.fg("borderMuted", "│") + " "
		+ truncateToWidth(text, width - 4, "…", true) + " " + theme.fg("borderMuted", "│");
	return [
		theme.fg("borderMuted", `╭${"─".repeat(width - 2)}╮`),
		row(theme.fg("accent", title)),
		...lines.map(row),
		row(theme.fg("muted", hint)),
		theme.fg("borderMuted", `╰${"─".repeat(width - 2)}╯`),
	];
}

function showOverlay(ui: ExtensionUIContext, title: string, lines: string[]): Promise<void> {
	return ui.custom<void>((tui, theme, kb, done) => {
		let top = 0, rows = 1, wrapped = lines, wrapWidth = 0;
		return {
			render(width) {
				if (width < 5) return [];
				if (wrapWidth !== width) {
					wrapWidth = width;
					wrapped = lines.flatMap((line) => wrapTextWithAnsi(line, width - 4));
				}
				rows = Math.max(1, Math.floor(tui.terminal.rows * 0.8) - 4);
				top = Math.min(top, Math.max(0, wrapped.length - rows));
				return previewBox(theme, width, title, wrapped.slice(top, top + rows),
					`${top + 1}–${Math.min(top + rows, wrapped.length)}/${wrapped.length}  ↑↓ / PgUp PgDn scroll  ·  Esc close`);
			},
			handleInput(data) {
				if (matchesKey(data, "escape") || kb.matches(data, "tui.select.cancel")) return done();
				if (kb.matches(data, "tui.select.up")) top--;
				else if (kb.matches(data, "tui.select.down")) top++;
				else if (kb.matches(data, "tui.select.pageUp")) top -= rows;
				else if (kb.matches(data, "tui.select.pageDown")) top += rows;
				else if (matchesKey(data, "home")) top = 0;
				else if (matchesKey(data, "end")) top = wrapped.length;
				else return;
				top = Math.max(0, top);
				tui.requestRender();
			},
			invalidate() { wrapWidth = 0; },
		};
	}, { overlay: true, overlayOptions: { width: "90%" } });
}

export interface PreviewItem {
	key: string;
	title: string;
	content: string | (() => Promise<string>);
}

export const previewText = (body: string) => stripTerminalSequences(body).replace(/\r\n?/g, "\n")
	.split("\n").map((line) => replaceControlCharacters(line.replace(/\t/g, "    "))).join("\n");
const linesOf = (body: string) => previewText(body).replace(/\n$/, "").split("\n");

export function mountComposerPreview(ui: ExtensionUIContext, expand: (key: string, body: string) => void) {
	let selected: { item: PreviewItem; body: Promise<string | undefined> } | undefined;
	let busy = false;
	let expanded = false;
	let disposed = false;
	const showCompact = () => {
		const current = selected;
		if (!current || expanded) return;
		const { item, body } = current;
		void body.then((content) => {
			if (selected !== current || expanded || content === undefined) return;
			const lines = linesOf(content);
			const hidden = Math.max(0, lines.length - 3);
			ui.setWidget(PREVIEW_WIDGET, (_tui, theme) => ({
				render: (width) => previewBox(theme, width, item.title + (hidden ? ` · ${hidden} more lines` : ""),
					lines.slice(0, 3), "Ctrl+Alt+E preview  ·  Ctrl+Alt+O expand"),
				invalidate() {},
			}), { placement: "aboveEditor" });
		});
	};
	const select = (item?: PreviewItem) => {
		if (disposed) return;
		if (item && selected?.item.key === item.key &&
			(typeof item.content === "string" ? selected.item.content === item.content : typeof selected.item.content === "function")) return;
		if (selected && !expanded) ui.setWidget(PREVIEW_WIDGET, undefined);
		selected = undefined;
		if (!item) return;
		const body = Promise.resolve().then(() => typeof item.content === "string" ? item.content : item.content()).catch(() => undefined);
		selected = { item, body };
		showCompact();
	};
	return {
		select,
		async action(action: "preview" | "expand") {
			if (busy || !selected) return;
			const current = selected;
			const isCurrent = () => selected === current;
			busy = true;
			try {
				const body = await current.body;
				if (!isCurrent()) return;
				if (body === undefined) throw new Error("Preview source unavailable; try /reload");
				if (action === "expand") {
					expand(current.item.key, body);
				} else {
					expanded = true;
					try {
						ui.setWidget(PREVIEW_WIDGET, undefined);
						await showOverlay(ui, current.item.title, linesOf(body));
					} finally {
						expanded = false;
						showCompact();
					}
				}
			} catch (error) {
				if (isCurrent()) ui.notify(String(error), "warning");
			} finally {
				busy = false;
			}
		},
		dispose() {
			select(undefined);
			disposed = true;
		},
	};
}
