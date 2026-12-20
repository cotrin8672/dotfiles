import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import input from "./input.ts";
import statusline from "./statusline.ts";
import tools from "./tools.ts";
import userImages from "./user-images.ts";
import "./model-icons.ts"; // patches the /model list on import

// Codex CLI style input box, a compact footer and tool call rows, sharing the colors in palette.ts.
export default function (pi: ExtensionAPI) {
	input(pi);
	statusline(pi);
	tools(pi);
	userImages(pi);
}
