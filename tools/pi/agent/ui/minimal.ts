import { homedir } from "node:os";
import { sep } from "node:path";
import type { ExtensionContext, Theme } from "@earendil-works/pi-coding-agent";
import { HStack, isViewportTUI, truncateToWidth, visibleWidth, VStack, type Component } from "@earendil-works/pi-tui";

export const ICONMARK = [
	"                             *****",
	"                         *************",
	"                             *************",
	"                                 *************",
	"                                     *************",
	"                     *********            ************",
	"   ******              ***********            ************",
	"************               ***********         ***************",
	"    ************               *********** ****************",
	"        ************               *******************",
	"            ************            **************",
	"                ************   ***************",
	"                    **********************",
	"                        *************",
	"                            *****",
];
const ICON_WIDTH = Math.max(...ICONMARK.map(visibleWidth));

export function composerRule(width: number, provider: string | undefined, model: string, effort: string, hiddenLines: number,
	border: (text: string) => string, theme: Pick<Theme, "fg" | "bold">): string {
	const scroll = hiddenLines ? ` ↓${hiddenLines} ` : "";
	const end = " ──";
	const suffix = ` > ${effort}`;
	const modelWidth = width - visibleWidth(scroll + suffix + end) - 2;
	if (modelWidth < 2) {
		const hint = truncateToWidth(scroll, width, "");
		return border(hint + "─".repeat(width - visibleWidth(hint)));
	}
	const prefix = provider ? theme.bold(theme.fg("text", provider)) + theme.fg("text", "/") : "";
	const name = truncateToWidth(prefix + theme.fg("text", model), modelWidth);
	const fill = width - visibleWidth(`${scroll} ${name}${suffix}${end}`);
	return border(scroll + "─".repeat(fill)) + " "
		+ name + theme.fg("muted", " > ")
		+ theme.bold(theme.fg("accent", effort)) + border(end);
}

export function cornerLine(width: number, left: string, right: string): string {
	const r = truncateToWidth(right, width);
	const room = width - visibleWidth(r);
	const l = room > 1 ? truncateToWidth(left, room - 1) : "";
	return l + " ".repeat(room - visibleWidth(l)) + r;
}

export function shortenPath(cwd: string, home = homedir()): string {
	if (cwd === home) return "~";
	const prefix = home.endsWith(sep) ? home : `${home}${sep}`;
	return cwd.startsWith(prefix) ? `~${sep}${cwd.slice(prefix.length)}` : cwd;
}

export function headerLine(width: number, path: string, branch: string | null | undefined, mode: string | undefined,
	percent: number | null | undefined, window: number | undefined, theme: Pick<Theme, "fg">): string {
	const size = window ? ` / ${window >= 1000 ? `${+(window / 1000).toFixed(1)}k` : window}` : "";
	const used = percent == null ? "—" : `${Math.round(percent)}%`;
	const left = (branch ? theme.fg("muted", `${branch} `) : "") + theme.fg("text", path) + (mode ? `  ${mode}` : "");
	const right = theme.fg("muted", "context ") + theme.fg("text", used) + theme.fg("muted", size);
	return cornerLine(width, left, right);
}

export function quietMcpAnnouncements(ui: ExtensionContext["ui"]): () => void {
	// Pi 1.7 has no setting to silence unsolicited MCP notices while still
	// leaving tools connected. Do not suppress explicit /mcp output or errors.
	const notify = ui.notify;
	const filtered: typeof notify = (message, type) => {
		if (message.startsWith("MCP servers need attention:\n")
			|| message === "MCP servers are still connecting; their tools become available once connected.") return;
		notify.call(ui, message, type);
	};
	ui.notify = filtered;
	return () => { if (ui.notify === filtered) ui.notify = notify; };
}

export function mountMinimalChrome(ctx: ExtensionContext): {
	refreshEmpty(): void; hideLogo(): void; dispose(): void;
} {
	let empty = false;
	let requestRender = () => {};
	const refreshEmpty = () => {
		empty = !ctx.sessionManager.getBranch().some((entry) => entry.type === "message" || entry.type === "compaction");
		requestRender();
	};
	refreshEmpty();
	const restoreNotify = quietMcpAnnouncements(ctx.ui);

	const path = shortenPath(ctx.cwd);
	ctx.ui.setFooter((tui, theme, git) => {
		requestRender = () => tui.requestRender();
		const unwatch = git.onBranchChange(requestRender);
		const header: Component = {
			invalidate() {},
			render(width) {
				const usage = ctx.getContextUsage();
				return [headerLine(width, path, git.getGitBranch(), git.getExtensionStatuses().get("modes"),
					usage?.percent, usage?.contextWindow ?? ctx.model?.contextWindow, theme), ""];
			},
		};

		// Pi 1.7 exposes setLayoutRoot but no getter. Keep its original scroll
		// view and input dock; only swap the scroll view out when it's empty.
		// Fall back to the document header if Pi's layout shape changes.
		const currentRoot = () => (tui as typeof tui & { layoutRoot?: Component & { children?: Component[] } }).layoutRoot;
		const original = currentRoot();
		const [transcript, dock] = original?.children ?? [];
		let resetLayout = () => {};
		if (isViewportTUI(tui) && original?.children?.length === 2 && "viewportHeight" in transcript) {
			const showLogo = ({ width, height }: { width: number; height: number }) => empty
				&& width >= ICON_WIDTH && height >= ICONMARK.length + 2 + Math.max(1, dock.render(width).length)
				&& transcript.render(width).every((line) => !line.trim());
			const logo: Component = {
				invalidate() {},
				render(width) {
					const indent = " ".repeat(Math.max(0, Math.floor((width - ICON_WIDTH) / 2)));
					return ICONMARK.map((line) => indent + theme.fg("dim", line));
				},
			};
			const emptyView = new HStack([{ component: logo, basis: 0, grow: 1 }], { align: "center" });
			const root = new VStack([
				{ component: header, basis: 2, shrink: 0, visible: ({ height }) => height >= 7 },
				{ component: transcript, basis: 0, grow: 1, minSize: 1, visible: (viewport) => !showLogo(viewport) },
				{ component: emptyView, basis: 0, grow: 1, minSize: 1, visible: showLogo },
				{ component: dock, basis: "auto", minSize: 1 },
			]);
			tui.setLayoutRoot(root);
			resetLayout = () => { if (currentRoot() === root) tui.setLayoutRoot(original); };
		} else {
			ctx.ui.setHeader(() => header);
		}

		return {
			invalidate() {}, render: () => [],
			dispose() { unwatch(); resetLayout(); },
		};
	});
	return {
		refreshEmpty,
		hideLogo() { empty = false; requestRender(); },
		dispose: restoreNotify,
	};
}
