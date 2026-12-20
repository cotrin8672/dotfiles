import { UserMessageComponent, type ExtensionAPI, type ExtensionUIContext } from "@earendil-works/pi-coding-agent";
import { IMAGE_PATH, loadThumb, rightThumbs, withoutShownPaths, type Thumb } from "./thumbs.ts";

// Sent user messages show the same thumbnails as the input box, right-aligned above the text,
// and the image paths that got a thumbnail are left out of the text.
// shortcut: pi 1.10.0 has no user-message renderer hook, so patch the exported component's rebuild/render
const thumbs = new Map<string, Thumb>();
let ui: ExtensionUIContext | undefined;

function thumbFor(path: string): Thumb {
	let thumb = thumbs.get(path);
	if (!thumb) thumbs.set(path, (thumb = loadThumb(path, path)));
	return thumb;
}

type Patched = {
	text: string;
	__origRender?: (this: unknown, width: number) => string[];
	__origRebuild?: (this: unknown) => void;
	render(width: number): string[];
	rebuild(): void;
};
const proto = UserMessageComponent.prototype as unknown as Patched;
proto.__origRender ??= proto.render;
proto.__origRebuild ??= proto.rebuild;
const render = proto.__origRender;
const rebuild = proto.__origRebuild;

proto.rebuild = function (this: Patched) {
	// The Markdown child copies the text when it is built; keep the full text for render().
	const text = this.text;
	this.text = withoutShownPaths(text, (path) => !!thumbFor(path).image);
	try {
		rebuild.call(this);
	} finally {
		this.text = text;
	}
};

proto.render = function (this: Patched, width: number) {
	const lines = render.call(this, width);
	const pictures = (this.text.match(IMAGE_PATH) ?? []).flatMap((path) => {
		const image = thumbFor(path).image;
		return image ? [image] : [];
	});
	if (pictures.length === 0 || !ui) return lines;
	const bg = ui.theme.getBgAnsi("userMessageBg");
	const fill = (text: string) => (text ? `${bg}${text}\x1b[49m` : "");
	return [...rightThumbs(pictures, width, fill), ...lines];
};

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		ui = ctx.ui;
	});
}
