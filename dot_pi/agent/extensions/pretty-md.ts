import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Markdown, visibleWidth } from "@earendil-works/pi-tui";

// Patches pi-tui's built-in Markdown renderer (shared instance via jiti virtual modules).
// shortcut: relies on private renderList/renderToken/theme fields, recheck after pi updates.
const P = Markdown.prototype as any;

let ui: { theme: { getBgAnsi(c: string): string } } | undefined;

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_e, ctx) => {
		ui = ctx.ui; // read .theme per render so /theme switches apply
	});

	// /reload re-runs this in the same process: always wrap pi's originals, never a previous patch
	P.__prettyMdOrig ??= { renderList: P.renderList, renderToken: P.renderToken };
	const { renderList, renderToken } = P.__prettyMdOrig;

	P.renderList = function (token: any, depth: number, width: number, ctx: any) {
		const t = this.theme;
		// "・" is 2 cols like "- ", so pi's hanging-indent math stays aligned
		this.theme = { ...t, listBullet: (m: string) => t.listBullet(m.replace(/^[-+*] /, "・")) };
		try {
			if (depth > 0) return renderList.call(this, token, depth, width, ctx);
			return renderList.call(this, token, depth, width - 2, ctx).map((l: string) => (l ? `  ${l}` : l));
		} finally {
			this.theme = t;
		}
	};

	// Code block = full-width card on a background, language right-aligned in the top padding row.
	const OPEN = "\u0000open",
		CLOSE = "\u0000close";
	P.renderToken = function (token: any, width: number, ...rest: any[]) {
		if (token.type !== "code") return renderToken.call(this, token, width, ...rest);
		const t = this.theme;
		let opened = false; // first border call is the opener, even for a bare ```
		this.theme = { ...t, codeBlockIndent: "", codeBlockBorder: () => (opened ? CLOSE : ((opened = true), OPEN)) };
		let lines: string[];
		try {
			lines = renderToken.call(this, token, width, ...rest);
		} finally {
			this.theme = t;
		}
		const bg = ui?.theme.getBgAnsi("toolPendingBg") ?? "\x1b[48;5;236m";
		// re-apply bg after highlighter resets so it doesn't punch holes in the card
		const fill = (s: string) => {
			const body = s.replace(/\x1b\[(0|49)?m/g, (m) => m + bg);
			return `${bg}${body}${" ".repeat(Math.max(0, width - visibleWidth(s)))}\x1b[49m`;
		};
		const label = t.codeBlockBorder(token.lang || "");
		const open = lines.indexOf(OPEN),
			close = lines.indexOf(CLOSE);
		return lines.map((l, i) =>
			i === open
				? fill(" ".repeat(Math.max(0, width - visibleWidth(label) - 1)) + label)
				: i === close
					? fill("")
					: i > open && i < close
						? fill(`  ${l}`)
						: l,
		);
	};
}
