import type { ExtensionAPI, Theme, ToolRenderers } from "@earendil-works/pi-coding-agent";
import { Box, Text, type Component, replaceControlCharacters, stripTerminalSequences, truncateToWidth } from "@earendil-works/pi-tui";

type Context = Parameters<NonNullable<ToolRenderers["renderCall"]>>[2];

function plain(text: string) {
	return stripTerminalSequences(text).split("\n").map(replaceControlCharacters).join("\n");
}

function clippedLines(lines: string[], padding: number): Component {
	return {
		invalidate() {},
		render(width) {
			if (width < 1) return [];
			const pad = " ".repeat(Math.min(padding, width - 1));
			return lines.map((line) => pad + truncateToWidth(line, width - pad.length));
		},
	};
}

export default function compactTools(pi: ExtensionAPI) {
	pi.registerToolRenderer((toolName, next) => {
		const native = next();
		// Keep native slot components separate from the compact row. In particular,
		// finish any native result renderer that started a timer while expanded.
		const calls = new WeakMap<object, Component>();
		const results = new WeakMap<object, Component>();

		function frame(component: Component, theme: Theme, ctx: Context) {
			if (native?.renderShell === "self") return component;
			const bg = ctx.isError ? "toolErrorBg" : ctx.isPartial ? "toolPendingBg" : "toolSuccessBg";
			const box = new Box(ctx.outputPad, 0, (line) => theme.bg(bg, line));
			box.addChild(component);
			return box;
		}

		const name = toolName.replace(/^mcp__(.+?)__/, "$1/");
		return {
			renderShell: "self",
			renderCall(args, theme, ctx) {
				if (ctx.expanded) {
					const component = native?.renderCall?.(args, theme, { ...ctx, lastComponent: calls.get(ctx.state) });
					if (component) {
						calls.set(ctx.state, component);
						return frame(component, theme, ctx);
					}
					const details = args == null ? "" : "\n" + plain(JSON.stringify(args, null, 2));
					return frame(new Text(theme.fg("toolTitle", name + details), 0, 0), theme, ctx);
				}
				const argument = [args?.command, args?.path, args?.pattern].find((value) => typeof value === "string");
				const preview = argument ? " · " + plain(argument).trim().replace(/\s+/g, " ") : "";
				const status = ctx.isError ? theme.fg("error", " failed") : ctx.executionStarted && ctx.isPartial ? theme.fg("muted", " running") : "";
				return clippedLines([theme.fg("toolTitle", name) + status + theme.fg("toolTitle", preview)], ctx.outputPad);
			},
			renderResult(result, options, theme, ctx) {
				const previous = results.get(ctx.state);
				const component = ctx.expanded || (previous && !options.isPartial)
					? native?.renderResult?.(result, options, theme, { ...ctx, lastComponent: previous })
					: undefined;
				if (component) results.set(ctx.state, component);
				if (ctx.expanded && component) return frame(component, theme, ctx);
				const output = result.content.filter((item) => item.type === "text").map((item) => plain(item.text)).join("\n");
				if (!ctx.expanded) {
					const lines = output.split("\n").map((line) => line.trim()).filter(Boolean);
					const tail = lines.slice(-2);
					if (lines.length > tail.length) tail[0] = "… " + tail[0];
					return clippedLines(tail.map((line) => theme.fg("text", line)), ctx.outputPad + 2);
				}
				return frame(new Text(theme.fg(ctx.isError ? "error" : "toolOutput", output), 0, 0), theme, ctx);
			},
		};
	});
}
