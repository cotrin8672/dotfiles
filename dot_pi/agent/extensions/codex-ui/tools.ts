import { readFileSync } from "node:fs";
import { isAbsolute, resolve } from "node:path";
import type { ExtensionAPI, Theme, ToolRenderers } from "@earendil-works/pi-coding-agent";
import {
	allocateImageId,
	getCapabilities,
	getImageDimensions,
	renderImage,
	truncateToWidth,
	visibleWidth,
	type Component,
} from "@earendil-works/pi-tui";
import { PALETTE, paint } from "./palette.ts";

// Tool calls: a state-colored `▌` left bar, a glyph per tool on the first row, and a spinner while
// running.
//   ▌  bash cd … && ls                              exit 0 · 5 lines · 0.4s
//   ▌   index.ts  1.3K
//   ▌   5:export type Scope = { v: 1; session: string }
// edit/write show a Claude Code style numbered diff; web_fetch shows the site's favicon (Kitty).
// Tools not listed in RENDERERS use a generic fallback renderer with DEFAULT_GLYPH, and @epicy/shell
// background-job notices (custom message `harness.shell.v1`) draw as a bash row.

type State = "running" | "done" | "error";
type Text = { type: string; text?: string };
type Result = { content: Text[]; details?: unknown };

/** What a result render learned, read by the header when it draws (same `context.state`). */
type Row = { finished?: boolean; error?: boolean; meta?: string; stat?: string; startedAt?: number };

/** The parts of pi's ToolRenderContext (not exported by the package) these renderers use. */
type ToolRenderContext<S> = {
	args: unknown;
	state: S;
	cwd: string;
	invalidate: () => void;
	isPartial: boolean;
	isError: boolean;
	durationMs: number | undefined;
};

const GLYPH: Record<string, string> = {
	bash: "\uf120",
	powershell: "\uf120",
	read: "\uf0f6",
	edit: "\uf040",
	write: "\uf0c7",
	search: "\uf002",
	grep: "\uf002",
	find: "\uf07c",
	ls: "\uf07b",
	web_fetch: "\uf0ac",
	web_search: "\uf0ac",
	web_find: "\uf002",
	spawn_subagent: "\u{f167a}",
};
const DEFAULT_GLYPH = "\uf0ad";
const SPINNER = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"];
const PREVIEW_LINES = 3;
const EXPANDED_LINES = 30;

// ── spinner ─────────────────────────────────────────────────────────────────

// One timer for every running call; it stops when none is left. A call that has not been drawn
// for STALE_MS (aborted, scrolled away) is dropped, so nothing spins forever.
const STALE_MS = 5000;
const spinning = new Map<() => void, number>();
let ticker: ReturnType<typeof setInterval> | undefined;
let frame = 0;
function spin(invalidate: () => void, on: boolean) {
	if (on) spinning.set(invalidate, Date.now());
	else spinning.delete(invalidate);
	if (spinning.size > 0 && !ticker) {
		ticker = setInterval(() => {
			frame = (frame + 1) % SPINNER.length;
			for (const [redraw, seen] of spinning) {
				if (Date.now() - seen > STALE_MS) spinning.delete(redraw);
				else redraw();
			}
			if (spinning.size === 0) stop();
		}, 100);
		ticker.unref();
	} else if (spinning.size === 0) stop();
}
function stop() {
	if (ticker) clearInterval(ticker);
	ticker = undefined;
}

// ── helpers ─────────────────────────────────────────────────────────────────

const seconds = (ms: number) => (ms < 1000 ? `${ms}ms` : `${(ms / 1000).toFixed(ms < 10_000 ? 1 : 0)}s`);
const textOf = (result: Result) => result.content.map((c) => c.text ?? "").join("\n");
const stateOf = (row: Row): State => (!row.finished ? "running" : row.error ? "error" : "done");
const barColor = (s: State) => PALETTE.tool[s];
const lines = (text: string) => text.replace(/\s+$/, "").split("\n").filter((l, i, all) => l !== "" || i < all.length - 1);

/** Git-style change count: green "+3", red "−1". */
function diffStat(t: Theme, added: number, removed: number): string {
	return [added ? paint(t, `+${added}`, PALETTE.meter.ok) : "", removed ? paint(t, `−${removed}`, PALETTE.meter.error) : ""]
		.filter(Boolean)
		.join(" ");
}

/** A component from a render function, so it reads `context.state` when it is drawn. */
const lazy = (render: (width: number) => readonly string[]): Component => ({ render, invalidate() {} });

// ── header and body ─────────────────────────────────────────────────────────

/** `▌ <glyph> <tool> <target> ······ <stat> <spinner> <meta>`; only the first word is bold. */
function header(t: Theme, tool: string, title: string, row: Row, ctx: Pick<ToolRenderContext<Row>, "invalidate">, glyph?: string): Component {
	return lazy((width) => {
		const s = stateOf(row);
		spin(ctx.invalidate, s === "running");
		const icon = glyph ?? GLYPH[tool] ?? DEFAULT_GLYPH;
		const elapsed = row.startedAt ? seconds(Date.now() - row.startedAt) : "";
		const timing =
			s === "running"
				? `${paint(t, SPINNER[frame]!, PALETTE.tool.running)} ${paint(t, elapsed, PALETTE.dim)}`
				: paint(t, row.meta ?? "", PALETTE.dim);
		const right = row.stat ? `${row.stat}  ${timing}` : timing;
		const space = title.indexOf(" ");
		const styled = space < 0 ? t.bold(title) : t.bold(title.slice(0, space)) + title.slice(space);
		const left = `${paint(t, "▌", barColor(s))} ${paint(t, icon, barColor(s))} `;
		const room = Math.max(1, width - visibleWidth(left) - visibleWidth(right) - 2);
		const shown = left + truncateToWidth(styled, room, "…");
		return [truncateToWidth(shown + " ".repeat(Math.max(1, width - visibleWidth(shown) - visibleWidth(right))) + right, width)];
	});
}

/** Body rows sit behind the same 1-cell bar, aligned under the header's title. */
function rowPrefix(t: Theme, row: Row, _i: number): string {
	return `${paint(t, "▌", barColor(stateOf(row)))}   `;
}

/** Rows behind the same bar. */
function body(t: Theme, row: Row, rows: string[]): Component {
	return lazy((width) => rows.map((r, i) => `${rowPrefix(t, row, i)}${truncateToWidth(r, width - 4, "…")}`));
}

function preview(t: Theme, text: string[], expanded: boolean, color: string = PALETTE.dim): string[] {
	const max = expanded ? EXPANDED_LINES : PREVIEW_LINES;
	const shown = text.slice(0, max).map((l) => paint(t, l, color));
	return text.length > max ? [...shown, paint(t, `… +${text.length - max} lines (ctrl+o to expand)`, PALETTE.dim)] : shown;
}

/** Record the outcome for the header: finished, error, timing and diff stat. */
function finish(row: Row, ctx: ToolRenderContext<Row>, meta: string, stat = "") {
	row.finished = !ctx.isPartial;
	row.error = ctx.isError;
	const time = ctx.durationMs === undefined ? "" : seconds(ctx.durationMs);
	row.meta = [meta, time].filter(Boolean).join(" · ");
	row.stat = stat;
}

// ── file diffs (edit / write) ───────────────────────────────────────────────

type DiffLine = { n: number; kind: " " | "+" | "-"; text: string };

/** `  42 - text` rows filled to the full width: green added, red removed, gray unchanged. */
function fileBlock(t: Theme, row: Row, diff: DiffLine[], more: number): Component {
	return lazy((width) => {
		const inner = width - 4;
		const rows = diff.map((d, i) => {
			const fill = d.kind === "+" ? PALETTE.diff.added : d.kind === "-" ? PALETTE.diff.removed : PALETTE.diff.code;
			const text = truncateToWidth(`${String(d.n).padStart(4)} ${d.kind} ${d.text}`, inner, "");
			return `${rowPrefix(t, row, i)}${paint(t, text + " ".repeat(Math.max(0, inner - visibleWidth(text))), PALETTE.text, fill)}`;
		});
		const tail = more > 0 ? [`${rowPrefix(t, row, 2)}${paint(t, `     … +${more} lines (ctrl+o to expand)`, PALETTE.dim)}`] : [];
		return [...rows, ...tail];
	});
}

/** The edit as a diff: common leading/trailing lines are context, the rest removed/added. */
function editDiff(oldText: string, newText: string, firstLine: number): DiffLine[] {
	const a = oldText.split("\n");
	const b = newText.split("\n");
	let head = 0;
	while (head < a.length && head < b.length && a[head] === b[head]) head++;
	let tail = 0;
	while (tail < a.length - head && tail < b.length - head && a[a.length - 1 - tail] === b[b.length - 1 - tail]) tail++;
	const ctxBefore = a.slice(Math.max(0, head - 1), head).map((text, i) => ({ n: firstLine + head - 1 + i, kind: " " as const, text }));
	const removed = a.slice(head, a.length - tail).map((text, i) => ({ n: firstLine + head + i, kind: "-" as const, text }));
	const added = b.slice(head, b.length - tail).map((text, i) => ({ n: firstLine + head + i, kind: "+" as const, text }));
	const afterStart = head + added.length;
	const ctxAfter = b.slice(b.length - tail, b.length - tail + 1).map((text) => ({ n: firstLine + afterStart, kind: " " as const, text }));
	return [...ctxBefore, ...removed, ...added, ...ctxAfter];
}

/** 1-based line where `text` now starts in the file, or 1 if it cannot be found. */
function lineOf(cwd: string, path: string, text: string): number {
	try {
		const file = readFileSync(isAbsolute(path) ? path : resolve(cwd, path), "utf8");
		const at = file.indexOf(text);
		return at < 0 ? 1 : file.slice(0, at).split("\n").length;
	} catch {
		return 1;
	}
}

// ── favicons (web_fetch) ────────────────────────────────────────────────────

// shortcut: favicons are fetched from the host web_fetch already reached, without @epicy/web's
// private-address checks; route through those checks if this ever fetches arbitrary hosts.
const favicons = new Map<string, Promise<string | undefined>>();

/** The site's favicon as PNG (base64): <link rel="icon"> from its page, then /favicon.ico. */
async function fetchFavicon(origin: string): Promise<string | undefined> {
	const get = (url: string) => fetch(url, { signal: AbortSignal.timeout(5000) }).catch(() => undefined);
	const page = await get(origin);
	const html = page?.ok ? await page.text() : "";
	const links = [...html.matchAll(/<link\b[^>]*>/gi)]
		.map((m) => m[0])
		.filter((tag) => /\brel=["']?[^"'>]*\bicon\b/i.test(tag))
		.map((tag) => /\bhref=["']?([^"'\s>]+)/i.exec(tag)?.[1])
		.filter((href): href is string => href !== undefined)
		.map((href) => new URL(href.replace(/&amp;/g, "&"), page?.url ?? origin).href)
		.filter((href) => href.startsWith("https://"));
	for (const url of [...links, new URL("/favicon.ico", origin).href]) {
		const icon = await get(url);
		if (!icon?.ok) continue;
		const bytes = Buffer.from(await icon.arrayBuffer());
		if (bytes[0] === 0x89 && bytes[1] === 0x50) return bytes.toString("base64");
	}
	return undefined;
}

/** Two cells: the favicon at screen column `column` when Kitty can draw it, else a globe glyph. */
function siteIcon(t: Theme, url: URL, column: number, ctx: ToolRenderContext<Row>, png: Map<string, string | undefined>): string {
	const fallback = `${paint(t, "\uf0ac", PALETTE.muted)} `;
	if (getCapabilities().images !== "kitty" || url.protocol !== "https:") return fallback;
	if (!favicons.has(url.origin)) {
		const job = fetchFavicon(url.origin);
		favicons.set(url.origin, job);
		void job.then((data) => {
			png.set(url.origin, data);
			ctx.invalidate();
		});
	}
	const data = png.get(url.origin);
	const dims = data && getImageDimensions(data, "image/png");
	const image = data && dims && renderImage(data, dims, { maxWidthCells: 2, maxHeightCells: 1, imageId: allocateImageId(), moveCursor: false });
	return image ? `${image.sequence}\x1b[${column + image.columns}G` : fallback;
}
const faviconData = new Map<string, string | undefined>();

// ── per tool ────────────────────────────────────────────────────────────────

type Args = Record<string, unknown>;
const str = (value: unknown) => (typeof value === "string" ? value : "");

function make(
	tool: string,
	title: (args: Args) => string,
	result: (t: Theme, r: Result, args: Args, row: Row, ctx: ToolRenderContext<Row>, expanded: boolean) => Component | undefined,
	glyph?: (t: Theme, args: Args, row: Row) => string,
): ToolRenderers {
	return {
		renderShell: "self",
		renderCall(args: Args, t: Theme, ctx: ToolRenderContext<Row>) {
			const row = ctx.state;
			row.startedAt ??= Date.now();
			return header(t, tool, title(args), row, ctx, glyph?.(t, args, row));
		},
		renderResult(r: Result, { expanded }: { expanded: boolean }, t: Theme, ctx: ToolRenderContext<Row>) {
			return result(t, r, ctx.args as Args, ctx.state, ctx, expanded) ?? lazy(() => []);
		},
	} as ToolRenderers;
}

const firstLine = (text: string) => text.split("\n")[0] ?? "";

/** bash and powershell share one row: @epicy/shell's `bash` also carries a state/log block in details. */
const shell = (tool: string): ToolRenderers =>
	make(
		tool,
		(a) => `${tool} ${firstLine(str(a.command))}`,
		(t, r, _a, row, ctx, expanded) => {
			const text = textOf(r);
			const details = r.details as { state?: string; exitCode?: number | null; jobId?: string } | undefined;
			// @epicy/shell puts a status block first, then a blank line, then the output.
			const output = details?.state !== undefined && text.includes("\n\n") ? text.slice(text.indexOf("\n\n") + 2) : text;
			const out = output === "(no output)" ? [] : lines(output);
			const meta =
				details?.state === "running"
					? `background ${details.jobId ?? ""}`
					: details?.exitCode != null
						? `exit ${details.exitCode} · ${out.length} lines`
						: `${out.length} lines`;
			finish(row, ctx, meta);
			return body(t, row, preview(t, out, expanded, ctx.isError ? PALETTE.meter.error : PALETTE.dim));
		},
	);

const RENDERERS: Record<string, ToolRenderers> = {
	bash: shell("bash"),
	powershell: shell("powershell"),
	read: make(
		"read",
		(a) => `read ${str(a.path)}`,
		(t, r, _a, row, ctx) => {
			const text = textOf(r);
			finish(row, ctx, ctx.isError ? "" : `${lines(text).length} lines`);
			return ctx.isError ? body(t, row, [paint(t, firstLine(text), PALETTE.meter.error)]) : undefined;
		},
	),
	edit: make(
		"edit",
		(a) => `edit ${str(a.path)}`,
		(t, r, a, row, ctx, expanded) => {
			if (ctx.isError) {
				finish(row, ctx, "");
				return body(t, row, [paint(t, firstLine(textOf(r)), PALETTE.meter.error)]);
			}
			const newText = str(a.new_string);
			const diff = editDiff(str(a.old_string), newText, lineOf(ctx.cwd, str(a.path), newText));
			finish(row, ctx, "", diffStat(t, diff.filter((d) => d.kind === "+").length, diff.filter((d) => d.kind === "-").length));
			const max = expanded ? diff.length : 12;
			return fileBlock(t, row, diff.slice(0, max), diff.length - max);
		},
	),
	write: make(
		"write",
		(a) => `write ${str(a.path)}`,
		(t, r, a, row, ctx, expanded) => {
			if (ctx.isError) {
				finish(row, ctx, "");
				return body(t, row, [paint(t, firstLine(textOf(r)), PALETTE.meter.error)]);
			}
			// shortcut: the old content is gone after the write, so the whole file shows as added
			// A trailing newline ends the last line; it is not a line of its own.
			const content = str(a.content).replace(/\n$/, "").split("\n");
			finish(row, ctx, "", diffStat(t, content.length, 0));
			const max = expanded ? EXPANDED_LINES : 4;
			const added = content.slice(0, max).map((text, i) => ({ n: i + 1, kind: "+" as const, text }));
			return fileBlock(t, row, added, content.length - max);
		},
	),
	search: make(
		"search",
		(a) => `search "${str(a.pattern)}"${a.path ? ` in ${str(a.path)}` : ""}`,
		(t, r, _a, row, ctx, expanded) => {
			const d = r.details as { matches?: { file: string; line: number; text: string }[]; countExact?: boolean; filesSeen?: number } | undefined;
			const matches = d?.matches ?? [];
			finish(row, ctx, `${matches.length}${d?.countExact === false ? "+" : ""} matches · ${d?.filesSeen ?? 0} files`);
			if (ctx.isError) return body(t, row, [paint(t, firstLine(textOf(r)), PALETTE.meter.error)]);
			const rows = matches.map((m) => `${paint(t, `${m.file}:${m.line}`, PALETTE.muted)}  ${paint(t, m.text.trim(), PALETTE.dim)}`);
			return body(t, row, preview(t, rows, expanded, PALETTE.text));
		},
	),
	find: make(
		"find",
		(a) => `find ${str(a.pattern)}${a.path ? ` in ${str(a.path)}` : ""}`,
		(t, r, _a, row, ctx, expanded) => {
			const out = lines(textOf(r));
			finish(row, ctx, ctx.isError ? "" : `${out.length} files`);
			return body(t, row, preview(t, out, expanded, ctx.isError ? PALETTE.meter.error : PALETTE.dim));
		},
	),
	ls: make(
		"ls",
		(a) => `ls ${str(a.path) || "."}`,
		(t, r, _a, row, ctx) => {
			const out = lines(textOf(r));
			finish(row, ctx, ctx.isError ? "" : `${out.length} entries`);
			return body(t, row, [paint(t, out.slice(0, 12).join("  "), ctx.isError ? PALETTE.meter.error : PALETTE.dim)]);
		},
	),
	web_search: make(
		"web_search",
		(a) => `web_search ${firstLine(Array.isArray(a.queries) ? a.queries.map(str).join(" · ") : str(a.query))}`,
		(t, r, _a, row, ctx, expanded) => {
			finish(row, ctx, "");
			return body(t, row, preview(t, lines(textOf(r)), expanded, ctx.isError ? PALETTE.meter.error : PALETTE.dim));
		},
	),
	web_find: make(
		"web_find",
		(a) => `web_find "${firstLine(str(a.pattern))}" in ${firstLine(str(a.ref))}`,
		(t, r, _a, row, ctx, expanded) => {
			finish(row, ctx, "");
			return body(t, row, preview(t, lines(textOf(r)), expanded, ctx.isError ? PALETTE.meter.error : PALETTE.dim));
		},
	),
	web_fetch: make(
		"web_fetch",
		(a) => {
			const url = URL.canParse(str(a.url)) ? new URL(str(a.url)) : undefined;
			return `web_fetch ${url ? url.host + url.pathname : str(a.url)}`;
		},
		(t, r, a, row, ctx) => {
			const text = textOf(r);
			const d = r.details as { finalUrl?: string; truncated?: boolean } | undefined;
			const url = URL.canParse(d?.finalUrl ?? str(a.url)) ? new URL(d?.finalUrl ?? str(a.url)) : undefined;
			const page = text.match(/<<<UNTRUSTED CONTENT>>>\n([\s\S]*?)<<<END UNTRUSTED CONTENT>>>/)?.[1] ?? "";
			const heading = page.match(/^#{1,2}\s+(.+)$/m)?.[1];
			// Headings often carry anchor links ("Changes[¶](#changes …)"); keep only the words.
			const title = heading?.replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[¶#]/g, "").trim() || url?.pathname || "";
			finish(row, ctx, ctx.isError ? "" : `${Math.ceil(Buffer.byteLength(page) / 1024)} KB${d?.truncated ? " (truncated)" : ""}`);
			if (ctx.isError || !url) return body(t, row, [paint(t, firstLine(text), PALETTE.meter.error)]);
			// Body rows start at screen column 5 (4-cell bar prefix), so the icon sits at column 5.
			return lazy((w) =>
				body(t, row, [`${siteIcon(t, url, 5, ctx, faviconData)} ${t.bold(title)}`, `   ${paint(t, url.host + url.pathname, PALETTE.dim)}`]).render(w),
			);
		},
	),
	spawn_subagent: make(
		"spawn_subagent",
		(a) => `${str(a.agent)} ${str(a.task)}`,
		(t, r, a, row, ctx, expanded) => {
			const d = r.details as { outcome?: string; requests?: number; model?: string } | undefined;
			const text = textOf(r);
			const answer = text.includes("\n\n") ? text.slice(text.indexOf("\n\n") + 2) : text;
			const thinking = str(a.thinking);
			const model = d?.model ?? str(a.model);
			finish(row, ctx, [d?.requests !== undefined ? `${d.requests} requests` : "", d?.outcome ?? ""].filter(Boolean).join(" · "));
			const who = [model && t.bold(model.split("/").pop()!), thinking && paint(t, `\u{f09d1} ${thinking}`, PALETTE.thinking[thinking] ?? PALETTE.dim)]
				.filter(Boolean)
				.join(" ");
			const rows = [...(who ? [who] : []), ...preview(t, lines(answer), expanded, ctx.isError ? PALETTE.meter.error : PALETTE.muted)];
			return body(t, row, rows);
		},
	),
};
RENDERERS.grep = RENDERERS.search!;

/** One-line `key=value` summary of an unknown tool's arguments. */
function summarizeArgs(args: Args): string {
	const show = (v: unknown) => (typeof v === "string" ? v : (JSON.stringify(v) ?? ""));
	return Object.entries(args)
		.map(([k, v]) => `${k}=${show(v)}`)
		.join(" ")
		.replace(/\s+/g, " ")
		.trim();
}

/** Undefined tools get the same header and preview body as the built-in ones. */
function fallback(tool: string): ToolRenderers {
	return make(
		tool,
		(a) => [tool, summarizeArgs(a)].filter(Boolean).join(" "),
		(t, r, _a, row, ctx, expanded) => {
			const out = lines(textOf(r));
			finish(row, ctx, ctx.isError ? "" : `${out.length} lines`);
			return body(t, row, preview(t, out, expanded, ctx.isError ? PALETTE.meter.error : PALETTE.dim));
		},
	);
}

/** `@epicy/shell` background-job notice (`harness.shell.v1`), drawn as a bash row. */
function shellNotice(message: { content: unknown }, expanded: boolean, t: Theme): Component {
	const text = typeof message.content === "string" ? message.content : textOf({ content: message.content as Text[] });
	const [head = "", ...rest] = text.split("\n");
	const parsed = /^(.*?): (job-\d+) after (\d+)ms$/.exec(head);
	const brief = parsed?.[1] ?? "";
	const error = !brief.startsWith("completed");
	const exit = /\(exitCode (\d+)\)/.exec(brief)?.[1];
	const block = rest.join("\n");
	const command = /^command: (.*)$/m.exec(block)?.[1] ?? "";
	const output = block.includes("\n\n") ? block.slice(block.indexOf("\n\n") + 2) : "";
	const out = output.trim() === "(no output)" ? [] : lines(output);
	const meta = [
		exit !== undefined ? `exit ${exit}` : brief.replace(/\s*\(.*$/, ""),
		`${out.length} lines`,
		parsed ? seconds(Number(parsed[3])) : "",
	]
		.filter(Boolean)
		.join(" · ");
	const row: Row = { finished: true, error, meta };
	const title = `bash ${firstLine(command) || parsed?.[2] || ""}`;
	const bodyComponent = body(t, row, preview(t, out, expanded, error ? PALETTE.meter.error : PALETTE.dim));
	const headerComponent = header(t, "bash", title, row, { invalidate() {} });
	return lazy((width) => [...headerComponent.render(width), ...bodyComponent.render(width)]);
}

export default function (pi: ExtensionAPI) {
	pi.registerToolRenderer((toolName) => RENDERERS[toolName] ?? fallback(toolName));
	pi.registerMessageRenderer("harness.shell.v1", (message, { expanded }, t) => shellNotice(message, expanded, t));
}
