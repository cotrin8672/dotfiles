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
