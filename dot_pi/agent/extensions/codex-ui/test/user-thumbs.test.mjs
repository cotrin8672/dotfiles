import assert from "node:assert/strict";
import { test } from "node:test";
import { rightThumbs } from "../thumbs.ts";

const fill = (text) => text;
const picture = (sequence, columns, rows = 1) => ({ sequence, columns, rows });

test("rightThumbs: one picture is flush right", () => {
  const rows = rightThumbs([picture("[A]", 4, 2)], 20, fill);
  assert.deepEqual(rows, [
    "                \x1b[17G[A]\x1b[21G",
    "                \x1b[17G\x1b[21G",
  ]);
});

test("rightThumbs: pictures sit side by side with one column gap, flush right", () => {
  const rows = rightThumbs([picture("[A]", 3), picture("[B]", 2)], 10, fill);
  assert.deepEqual(rows, ["    \x1b[5G[A]\x1b[8G\x1b[9G[B]\x1b[11G"]);
});

test("rightThumbs: wraps when the group is wider than the row", () => {
  const rows = rightThumbs([picture("[A]", 4), picture("[B]", 8)], 8, fill);
  assert.deepEqual(rows, [
    "    \x1b[5G[A]\x1b[9G",
    "\x1b[1G[B]\x1b[9G",
  ]);
});

test("inlineIcon: icon after the 4 prefix columns, text shifted 3 columns", async () => {
  const { inlineIcon } = await import("../thumbs.ts");
  assert.equal(inlineIcon("→ ✓ gpt-6 [openai]", 4, "<I>", 80), "→ ✓ \x1b[5G<I>\x1b[8Ggpt-6 [openai]\x1b[0m");
});

test("inlineIcon: the text after the icon is cut to the remaining width", async () => {
  const { inlineIcon } = await import("../thumbs.ts");
  const row = inlineIcon("    abcdefghij", 4, "<I>", 12).replaceAll("\x1b[0m", "");
  assert.equal(row, "    \x1b[5G<I>\x1b[8Gabcd…");
});

test("withoutShownPaths: drops only the paths that show as thumbnails", async () => {
  const { withoutShownPaths } = await import("../thumbs.ts");
  const text = "C:\\tmp\\a.png look at this\nand /tmp/b.png too";
  assert.equal(withoutShownPaths(text, (p) => p.endsWith("a.png")), "look at this\nand /tmp/b.png too");
  assert.equal(withoutShownPaths("C:\\tmp\\a.png", () => true), "");
});
