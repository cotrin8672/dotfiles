import type { Theme } from "@earendil-works/pi-coding-agent";
import { parseColor } from "@earendil-works/pi-tui";

// Every color of the input box and the footer, in one place. Pi's "system" theme maps its tokens to
// the terminal's bright ANSI colors; these defaults are pi's dark theme, which reads softer.
// Edit here, or generate this file later (for example from laztty's Lua config).
export const PALETTE = {
	text: "#dee0e1",
	muted: "#9da5a9",
	dim: "#7e888e",
	accent: "#a798d7", // [image #N] markers, image chips
	work: "#d8a657", // extra-account model name in the footer
	box: "#213b49", // input box fill
	// Selected completion row: Codex's picker color (codex-rs/tui style.rs UI_ACCENT).
	selectedFg: "#000000",
	selectedBg: "#63a8f8",
	meter: { ok: "#68b78d", warn: "#cd9a22", error: "#ea7f81", track: "#5a5c5d" },
	// Tool calls: left bar per state, and Claude Code style file blocks.
	tool: { running: "#7dbbd1", done: "#68b78d", error: "#ea7f81" },
	diff: { added: "#26412f", removed: "#4a2a2d", code: "#34383b" },
	thinking: {
		off: "#6c767b",
		minimal: "#68808d",
		low: "#5489a4",
		medium: "#6185cc",
		high: "#9776e5",
		xhigh: "#de54c1",
		max: "#fe5462",
	} as Record<string, string>,
};

/** Style `text` with palette hex colors; an invalid value is skipped. */
export function paint(t: Theme, text: string, fg?: string, bg?: string, bold = false): string {
	const fgColor = fg ? parseColor(fg) : null;
	const bgColor = bg ? parseColor(bg) : null;
	return t.style(text, { ...(fgColor && { fg: fgColor }), ...(bgColor && { bg: bgColor }), bold });
}
