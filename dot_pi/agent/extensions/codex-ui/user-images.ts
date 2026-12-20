import { UserMessageComponent, type ExtensionAPI, type ExtensionUIContext } from "@earendil-works/pi-coding-agent";
import { IMAGE_PATH, loadThumb, rightThumbs, type Thumb } from "./thumbs.ts";

// Sent user messages show the same thumbnails as the input box, right-aligned above the text.
// shortcut: pi-tui 1.10.0 has no user-message renderer hook, so patch the exported component class
const thumbs = new Map<string, Thumb>();
let ui: ExtensionUIContext | undefined;

type Patched = { text?: string; __origRender?: (this: unknown, width: number) => string[]; render(width: number): string[] };
const proto = UserMessageComponent.prototype as unknown as Patched;
proto.__origRender ??= proto.render;
const render = proto.__origRender;
proto.render = function (width: number) {
	const lines = render.call(this, width);
	const paths = (this as Patched).text?.match(IMAGE_PATH) ?? [];
	if (paths.length === 0 || lines.length === 0 || !ui) return lines;
	const pictures = paths.flatMap((path) => {
		let thumb = thumbs.get(path);
		if (!thumb) thumbs.set(path, (thumb = loadThumb(path, path)));
		return thumb.image ? [thumb.image] : [];
	});
	if (pictures.length === 0) return lines;
	const bg = ui.theme.getBgAnsi("userMessageBg");
	const fill = (text: string) => (text ? `${bg}${text}\x1b[49m` : "");
	return [...rightThumbs(pictures, width, fill), ...lines];
};

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		ui = ctx.ui;
	});
}
