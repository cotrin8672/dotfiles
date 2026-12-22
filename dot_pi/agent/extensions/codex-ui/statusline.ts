import type { ExtensionAPI, ExtensionContext, Theme } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { PALETTE, paint } from "./palette.ts";

// Footer:
//   <session title>                            ███▌       21%  Opus 5.5  󰧑 high
//   ~\ghq\github.com\cotrin8672\epicy  main        mode: orchestrate
//   <statuses other extensions set with ctx.ui.setStatus>
// Nerd Font glyphs: 󰧑 (thinking) and  (branch).

const METER_CELLS = 10;
const EIGHTHS = ["", "▏", "▎", "▍", "▌", "▋", "▊", "▉"];

/** Same thresholds as pi's built-in footer: yellow above 70 %, red above 90 %. */
function level(percent: number): string {
	const { ok, warn, error } = PALETTE.meter;
	return percent > 90 ? error : percent > 70 ? warn : ok;
}

/** Smooth bar (1/8 cell steps) on a solid gray track, including the tip cell. */
function meter(t: Theme, percent: number | null): string {
	const filled = ((percent ?? 0) / 100) * METER_CELLS;
	const whole = Math.min(METER_CELLS, Math.floor(filled));
	const tip = whole < METER_CELLS ? EIGHTHS[Math.floor((filled - whole) * 8)]! : "";
	const bar = "█".repeat(whole) + tip;
	const track = paint(t, bar + " ".repeat(METER_CELLS - visibleWidth(bar)), level(percent ?? 0), PALETTE.meter.track);
	const label = percent === null ? paint(t, "  ?", PALETTE.dim) : paint(t, `${Math.round(percent)}%`.padStart(3), level(percent));
	return `${track} ${label}`;
}

/** Pi's catalogue name without the vendor prefix: "Claude Opus 5.5 (latest)" → "Opus 5.5". */
function modelAlias(name: string): string {
	return name.replace(/^Claude\s+/, "").replace(/\s*\(latest\)$/, "");
}

function thinking(t: Theme, level: string): string {
	return paint(t, `󰧑 ${level}`, PALETTE.thinking[level] ?? PALETTE.dim);
}

function shortCwd(cwd: string): string {
	const home = process.env.USERPROFILE ?? process.env.HOME;
	return home && cwd.toLowerCase().startsWith(home.toLowerCase()) ? `~${cwd.slice(home.length)}` : cwd;
}

function spread(left: string, right: string, width: number): string {
	const room = width - visibleWidth(right) - 2;
	const shown = room > 0 ? truncateToWidth(left, room, "…") : "";
	return truncateToWidth(shown + " ".repeat(Math.max(1, width - visibleWidth(shown) - visibleWidth(right))) + right, width);
}

function render(pi: ExtensionAPI, ctx: ExtensionContext, t: Theme, branch: string | null, statuses: ReadonlyMap<string, string>, width: number) {
	const title = ctx.sessionManager.getSessionName();
	const model = ctx.model
		? paint(t, modelAlias(ctx.model.name ?? ctx.model.id), /-\d+$/.test(ctx.model.provider) ? PALETTE.work : undefined, undefined, true)
		: paint(t, "no model", PALETTE.dim);
	const right = `${meter(t, ctx.getContextUsage()?.percent ?? null)}  ${model}  ${thinking(t, pi.getThinkingLevel())}`;
	const modeName = statuses.get("epicy-mode")?.replace(/^mode:\s*/, "").trim();
	const mode = modeName ? `${paint(t, "mode:", PALETTE.dim)} ${paint(t, modeName, PALETTE.accent)}` : "";
	const cwdLine = paint(t, shortCwd(ctx.cwd) + (branch ? `   ${branch}` : ""), PALETTE.dim);
	const lines = [
		spread(title ? title : paint(t, "new session", PALETTE.dim), right, width),
		spread(cwdLine, mode, width),
	];
	// Keep other extensions' statuses, as pi's own footer does (sorted by key, one line).
	const rest = [...statuses.entries()].filter(([key]) => key !== "epicy-mode");
	if (rest.length > 0) {
		const line = rest.sort(([a], [b]) => a.localeCompare(b)).map(([, text]) => text.replace(/[\r\n]+/g, " "));
		lines.push(truncateToWidth(line.join(" "), width, paint(t, "…", PALETTE.dim)));
	}
	return lines;
}

export default function (pi: ExtensionAPI) {
	pi.on("session_start", (_event, ctx) => {
		ctx.ui.setFooter((tui, theme, footerData) => {
			const unsubscribe = footerData.onBranchChange(() => tui.requestRender());
			return {
				dispose: unsubscribe,
				invalidate() {},
				render: (width: number) => render(pi, ctx, theme, footerData.getGitBranch(), footerData.getExtensionStatuses(), width),
			};
		});
	});
}
