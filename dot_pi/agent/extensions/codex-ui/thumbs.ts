import { readFileSync, statSync } from "node:fs";
import { extname } from "node:path";
import { allocateImageId, getCapabilities, getImageDimensions, renderImage } from "@earendil-works/pi-tui";

// Kitty thumbnails for image paths in the input box and in sent user messages.
// shortcut: pi-tui caches only the first Kitty image of a row, so the others are resent when images redraw

const THUMB = { maxWidthCells: 24, maxHeightCells: 5 };
const MAX_IMAGE_BYTES = 20 * 1024 * 1024;
const MIME: Record<string, string> = { ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".gif": "image/gif", ".webp": "image/webp" };
// shortcut: paths with spaces are not detected, quote-aware parsing if that matters
export const IMAGE_PATH = /(?:[A-Za-z]:[\\/]|\/|~[\\/])[^\s"'<>|]*\.(?:png|jpe?g|gif|webp)/gi;

export type Thumb = { label: string; image?: { sequence: string; columns: number; rows: number } };

/** Reads the file once; `image` is set only when the terminal can draw it with the Kitty protocol. */
export function loadThumb(path: string, label: string): Thumb {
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

/** Pictures packed to the right edge of `width`, padded with `fill`; shared with sent user messages. */
export function rightThumbs(pictures: { sequence: string; columns: number; rows: number }[], width: number, fill: (text: string) => string): string[] {
	const GAP = 1;
	const groups: (typeof pictures)[] = [];
	let used = Infinity;
	for (const picture of pictures) {
		if (used + GAP + picture.columns > width) {
			groups.push([]);
			used = 0;
		}
		groups.at(-1)!.push(picture);
		used += (used === 0 ? 0 : GAP) + picture.columns;
	}
	const rows: string[] = [];
	for (const group of groups) {
		const total = group.reduce((n, p) => n + p.columns, 0) + GAP * (group.length - 1);
		const start = Math.max(1, width - total + 1);
		const height = Math.max(...group.map((p) => p.rows));
		for (let row = 0; row < height; row++) {
			let line = fill(" ".repeat(start - 1));
			let col = start;
			for (const [i, picture] of group.entries()) {
				line += `\x1b[${col}G`;
				if (row === 0) line += picture.sequence;
				else if (row >= picture.rows) line += fill(" ".repeat(picture.columns));
				col += picture.columns;
				if (i < group.length - 1) {
					line += `\x1b[${col}G`;
					col += GAP;
				}
			}
			rows.push(line + `\x1b[${col}G` + fill(" ".repeat(Math.max(0, width - col + 1))));
		}
	}
	return rows;
}
