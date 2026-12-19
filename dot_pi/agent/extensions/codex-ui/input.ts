import { readFileSync, statSync } from "node:fs";
import { basename, extname } from "node:path";
import { CustomEditor, type ExtensionAPI, type ExtensionContext, type KeybindingsManager } from "@earendil-works/pi-coding-agent";
import {
	allocateImageId,
	getCapabilities,
	getImageDimensions,
	renderImage,
	truncateToWidth,
	visibleWidth,
	type EditorTheme,
	type TUI,
	type TuiMouseEvent,
} from "@earendil-works/pi-tui";
import { PALETTE, paint } from "./palette.ts";

// Codex CLI style input box (codex-rs/tui chat_composer): no border, shaded block with a blank
// row above and below, bold `›` prompt, dim placeholder, completions above the input.
// Attached images (Ctrl+V screenshots or image paths) show as thumbnails at the top of the box.
// shortcut: pi-tui caches only the first Kitty image of a row, so the others are resent when images redraw
// The footer / status bar is left to pi.

const PLACEHOLDER = "Ask pi to do anything";
// SelectList starts the selected row with this prefix; after the 2-column padding.
const SELECTED_PREFIX = "  → ";
// End of pi-tui's fake cursor cell (FAKE_CURSOR_END, not exported).
const FAKE_CURSOR_END = "\x1b_pi:/fc\x07";

const THUMB = { maxWidthCells: 24, maxHeightCells: 5 };
const MAX_IMAGE_BYTES = 20 * 1024 * 1024;
const MIME: Record<string, string> = { ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp" };
// shortcut: paths with spaces are not detected, quote-aware parsing if that matters
const IMAGE_PATH = /(?:[A-Za-z]:[\\/]|\/|~[\\/])[^\s"'<>|]*\.(?:png|jpe?g|gif|webp)/gi;

// shortcut: private Editor fields (pi-tui 1.10.0); switch to public APIs if pi-tui adds them
type EditorInternals = {
	renderedAutocompleteHeight: number;
	renderedVisibleLineCount: number;
	pastes: Map<number, string>;
	pasteCounter: number;
};

type Thumb = { label: string; image?: { sequence: string; columns: number; rows: number } };

function fit(line: string, width: number): string {
	const text = truncateToWidth(line, width, "");
	return text + " ".repeat(Math.max(0, width - visibleWidth(text)));
}

/** Reads the file once; `image` is set only when the terminal can draw it with the Kitty protocol. */
function loadThumb(path: string, label: string): Thumb {
	const mime = MIME[extname(path).toLowerCase()] ?? "image/png";
	// shortcut: Kitty accepts PNG only; other formats get the text chip until a transcoder is used here
	if (getCapabilities().images !== "kitty" || mime !== "image/png") return { label };
	try {
		if (statSync(path).size > MAX_IMAGE_BYTES) return { label };
		const data = readFileSync(path).toString("base64");
		const dims = getImageDimensions(data, mime);
		const image = dims && renderImage(data, dims, { ...THUMB, imageId: allocateImageId(), moveCursor: false });
		return { label, ...(image && { image }) };
	} catch {
		return { label };
	}
}

class CodexEditor extends CustomEditor {
	private readonly ctx: ExtensionContext;
	private readonly thumbs = new Map<string, Thumb>();
	private readonly imagePastes = new Set<number>();
	private thumbRows = 0;

	constructor(tui: TUI, theme: EditorTheme, keybindings: KeybindingsManager, ctx: ExtensionContext) {
		// paddingX 2 leaves room for the "› " prompt.
		super(
			tui,
			{
				...theme,
				// Plain selected row (render() fills it); the rest in palette colors instead of the theme's.
				selectList: {
					selectedPrefix: (text: string) => text,
					selectedText: (text: string) => text,
					description: (text: string) => paint(ctx.ui.theme, text, PALETTE.muted),
					scrollInfo: (text: string) => paint(ctx.ui.theme, text, PALETTE.dim),
					noMatch: (text: string) => paint(ctx.ui.theme, text, PALETTE.dim),
				},
			},
			keybindings,
			{ paddingX: 2 },
		);
		this.ctx = ctx;
	}

	// Pi copies the editorPaddingX setting onto custom editors; the prompt needs 2 columns.
	setPaddingX(): void {
		super.setPaddingX(2);
	}

	private get internals(): EditorInternals {
		return this as unknown as EditorInternals;
	}

	// Pi inserts a pasted screenshot as its temp file path. Keep the path for submit (pi attaches
	// the image from it) but show a short atomic marker: pi-tui's own paste marker, relabelled.
	insertTextAtCursor(text: string): void {
		const match = /^(\s*)(\S+)(\s*)$/.exec(text);
		const path = match?.[2];
		if (!match || !path || !new RegExp(`^${IMAGE_PATH.source}$`, "i").test(path)) return super.insertTextAtCursor(text);
		const editor = this.internals;
		const id = ++editor.pasteCounter;
		editor.pastes.set(id, path);
		this.imagePastes.add(id);
		// Pi inserts the bare path; keep it apart from neighbouring text so the path stays one token on submit.
		const { line, col } = this.getCursor();
		const current = this.getLines()[line] ?? "";
		const lead = match[1] || (col > 0 && !/\s/.test(current[col - 1]!) ? " " : "");
		const trail = match[3] || (col < current.length && !/\s/.test(current[col]!) ? " " : "");
		super.insertTextAtCursor(`${lead}[paste #${id}]${trail || " "}`);
	}

	// shortcut: blank rows replace the borders, so long inputs lose the "↑/↓ N more" hint
	protected renderTopBorder(width: number): string {
		return " ".repeat(width);
	}

	protected renderBottomBorder(width: number): string {
		return " ".repeat(width);
	}

	/** Thumbnails side by side on the box fill, wrapping to a new row group when the width runs out. */
	private renderThumbs(width: number): string[] {
		const thm = this.ctx.ui.theme;
		const fill = (text: string) => paint(thm, text, undefined, PALETTE.box);
		const text = this.getText();
		// Pasted screenshots (markers still in the text), then image paths typed or dropped as text.
		const images: [string, string][] = [
			...[...this.imagePastes]
				.filter((id) => text.includes(`[paste #${id}]`))
				.map((id): [string, string] => [this.internals.pastes.get(id) ?? "", `image #${id}`]),
			...(text.match(IMAGE_PATH) ?? []).map((path): [string, string] => [path, basename(path)]),
		];
		const thumbs = images.map(([path, label]) => {
			let thumb = this.thumbs.get(path);
			if (!thumb) this.thumbs.set(path, (thumb = loadThumb(path, label)));
			return thumb;
		});
		if (thumbs.length === 0) return [];

		// Terminals without Kitty graphics (or failed loads) get one row of text chips.
		const chips = thumbs.filter((thumb) => !thumb.image).map((thumb) => `${paint(thm, "▣", PALETTE.accent)} ${thumb.label}`);
		const pictures = thumbs.flatMap((thumb) => (thumb.image ? [thumb.image] : []));

		// Lay pictures out left to right from column 3 with one blank column between them.
		const groups: (typeof pictures)[] = [];
		let used = Infinity;
		for (const picture of pictures) {
			if (used + 1 + picture.columns > width - 2) {
				groups.push([]);
				used = 0;
			}
			groups.at(-1)!.push(picture);
			used += (used === 0 ? 0 : 1) + picture.columns;
		}

		const rows: string[] = [];
		for (const group of groups) {
			const height = Math.max(...group.map((picture) => picture.rows));
			for (let row = 0; row < height; row++) {
				// Jump over image cells (CSI G) instead of writing on them, so the pictures stay; fill
				// the gaps and the space under shorter pictures with the box color.
				let line = fill("  ");
				let col = 3;
				for (const picture of group) {
					line += `\x1b[${col}G`;
					if (row === 0) line += picture.sequence;
					else if (row >= picture.rows) line += fill(" ".repeat(picture.columns));
					line += `\x1b[${col + picture.columns}G` + fill(" ");
					col += picture.columns + 1;
				}
				rows.push(line + fill(" ".repeat(Math.max(0, width - col + 1))));
			}
			rows.push(fill(" ".repeat(width)));
		}
		if (chips.length > 0) rows.push(fill(fit(`  ${chips.join("   ")}`, width)), fill(" ".repeat(width)));
		return rows;
	}

	render(width: number): string[] {
		const lines = [...super.render(width)];
		const menuRows = this.internals.renderedAutocompleteHeight;
		const menu = lines.splice(lines.length - menuRows, menuRows);

		const thm = this.ctx.ui.theme;
		const box = lines.map((line, row) => {
			if (row === 0 || row === lines.length - 1) return line;
			let body = line.slice(2).trimEnd();
			for (const id of this.imagePastes) body = body.replace(`[paste #${id}]`, paint(thm, `[image #${id}]`, PALETTE.accent));
			if (row === 1 && this.getText() === "") {
				// The cursor block sits on the placeholder's first letter, like Codex.
				const cursor = body.replace(` ${FAKE_CURSOR_END}`, PLACEHOLDER[0]! + FAKE_CURSOR_END);
				body = cursor === body ? paint(thm, PLACEHOLDER, PALETTE.dim) : cursor + paint(thm, PLACEHOLDER.slice(1), PALETTE.dim);
			}
			return fit(`${row === 1 ? thm.bold("›") : " "} ${body}`, width);
		});
		const thumbs = this.renderThumbs(width);
		this.thumbRows = thumbs.length;
		const rows = menu.map((line) => (line.startsWith(SELECTED_PREFIX) ? paint(thm, fit(line, width), PALETTE.selectedFg, PALETTE.selectedBg) : line));
		const shaded = box.map((line) => paint(thm, line, undefined, PALETTE.box));
		return [...rows, shaded[0]!, ...thumbs, ...shaded.slice(1)];
	}

	// Rows above the text (menu, thumbnails) moved; map clicks back to the layout Editor expects.
	handleMouse(event: TuiMouseEvent) {
		const { renderedAutocompleteHeight: menuRows, renderedVisibleLineCount: textRows } = this.internals;
		if (event.y < menuRows) return super.handleMouse({ ...event, y: textRows + 2 + event.y });
		const y = event.y - menuRows;
		if (y > 0 && y <= this.thumbRows) return { handled: true, focus: true };
		return super.handleMouse({ ...event, y: y === 0 ? 0 : y - this.thumbRows });
	}
}

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		ctx.ui.setEditorComponent((tui, theme, keybindings) => new CodexEditor(tui, theme, keybindings, ctx));
	});
}
