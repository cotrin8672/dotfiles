import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// /pkg: pick an action, then a package, run it, reload.
export default function (pi: ExtensionAPI) {
	pi.registerCommand("pkg", {
		description: "Interactive package manager (remove / update)",
		handler: async (_args, ctx) => {
			const action = await ctx.ui.select("pkg", ["update", "remove", "update all"]);
			if (!action) return;

			let args: string[];
			if (action === "update all") {
				args = ["update", "--extensions"];
			} else {
				const list = await pi.exec("pi", ["list"]);
				// source lines have 2-space indent; path lines have 4
				const pkgs = list.stdout.split(/\r?\n/).filter((l) => /^ {2}\S/.test(l)).map((l) => l.trim());
				if (!pkgs.length) return ctx.ui.notify("no packages", "info");
				const src = await ctx.ui.select(`${action} which?`, pkgs);
				if (!src) return;
				if (action === "remove" && !(await ctx.ui.confirm("remove", src))) return;
				args = [action, src];
			}

			const r = await pi.exec("pi", args);
			ctx.ui.notify(r.code === 0 ? `ok: pi ${args.join(" ")}` : `failed: ${r.stderr || r.stdout}`, r.code === 0 ? "info" : "error");
			if (r.code === 0) await ctx.reload();
		},
	});
}
