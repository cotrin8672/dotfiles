import { readFileSync } from "node:fs";
import { ModelSelectorComponent } from "@earendil-works/pi-coding-agent";
import { inlineIcon } from "./thumbs.ts";
import {
	allocateImageId,
	getCapabilities,
	getImageDimensions,
	renderImage,
	Text,
	type Component,
} from "@earendil-works/pi-tui";

// /model rows get a provider icon (Kitty graphics) after the cursor and ✓ columns, like pig.
// Icons: @lobehub/icons-static-png 2.13.0 (MIT), dark variants as a 14px icon centred on 18x18.
// shortcut: baked for 9x18px cells so Kitty draws them 1:1; after a font change, rebuild from the 640px sources:
//   magick <name>.png -filter Lanczos -resize 14x14 -background none -gravity center -extent 18x18 PNG32:icons/<name>.png
// shortcut: patches ModelSelectorComponent's private updateList/listContainer (pi 1.10.0); recheck after pi updates

const ICON_FILE: Record<string, string> = {
	anthropic: "anthropic.png",
	"openai-codex": "openai.png",
	openai: "openai.png",
	"opencode-go": "opencode.png",
	opencode: "opencode.png",
	antigravity: "gemini.png",
	google: "gemini.png",
};
// Icons go after the "→ " cursor and "✓ " current marker columns.
const PREFIX_COLS = 4;

const pngs = new Map<string, string | undefined>();
function iconData(provider: string): string | undefined {
	const file = ICON_FILE[provider];
	if (!file) return undefined;
	if (!pngs.has(file)) {
		try {
			pngs.set(file, readFileSync(new URL(`./icons/${file}`, import.meta.url)).toString("base64"));
		} catch {
			pngs.set(file, undefined);
		}
	}
	return pngs.get(file);
}

// One Kitty image id per (row, provider): pi-tui deletes an image by id when its line changes, so rows
// must not share ids, and an unchanged row keeps the same bytes and is not resent.
const sequences = new Map<string, string | undefined>();
function iconSequence(row: number, provider: string): string | undefined {
	const key = `${row}:${provider}`;
	if (!sequences.has(key)) {
		const data = iconData(provider);
		const dims = data && getImageDimensions(data, "image/png");
		const image = dims && renderImage(data, dims, { maxWidthCells: 2, maxHeightCells: 1, imageId: allocateImageId(), moveCursor: false });
		sequences.set(key, image ? image.sequence : undefined);
	}
	return sequences.get(key);
}

type Selector = { listContainer: { children: Component[] }; filteredModels: { provider: string }[]; __codexIconsOrig?: () => void; updateList(): void };
const proto = ModelSelectorComponent.prototype as unknown as Selector;
proto.__codexIconsOrig ??= proto.updateList;
const updateList = proto.__codexIconsOrig;
proto.updateList = function (this: Selector) {
	updateList.call(this);
	if (getCapabilities().images !== "kitty") return;
	const providers = [...new Set(this.filteredModels.map((m) => m.provider))];
	let row = 0;
	this.listContainer.children = this.listContainer.children.map((child) => {
		if (!(child instanceof Text)) return child;
		const text = (child as unknown as { text: string }).text;
		const provider = providers.find((p) => text.includes(`[${p}]`));
		const icon = provider && iconSequence(row++, provider);
		if (!icon) return child;
		return { render: (width: number) => [inlineIcon(text, PREFIX_COLS, icon, width)], invalidate() {} };
	});
};
