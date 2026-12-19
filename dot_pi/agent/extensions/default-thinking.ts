import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// On model switch, reset thinking to modelThinkingLevels[provider/id] ?? defaultThinkingLevel.
export default function (pi: ExtensionAPI) {
	pi.on("model_select", async (event) => {
		const s = pi.getSettings() as {
			defaultThinkingLevel?: string;
			modelThinkingLevels?: Record<string, string>;
		};
		const level = s.modelThinkingLevels?.[`${event.model.provider}/${event.model.id}`] ?? s.defaultThinkingLevel ?? "medium";
		pi.setThinkingLevel(level as Parameters<typeof pi.setThinkingLevel>[0]);
	});
}
