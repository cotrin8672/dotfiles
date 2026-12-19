import assert from "node:assert/strict";
import { test } from "node:test";
import { visibleWidth } from "@earendil-works/pi-tui";
import tools from "../tools.ts";

let resolve;
tools({ registerToolRenderer: (resolver) => { resolve = resolver; } });
const theme = { style: (text) => text, bold: (text) => text };

for (const [name, args, title] of [
  ["web_search", { queries: ["pi renderer", "laztty"] }, "web_search pi renderer · laztty"],
  ["web_find", { pattern: "registerToolRenderer", ref: "page:1" }, 'web_find "registerToolRenderer" in page:1'],
]) {
  test(`${name}: header, partial result, expansion, error and width`, () => {
    const renderer = resolve(name, () => undefined);
    assert.equal(renderer.renderShell, "self");
    const ctx = { args, state: {}, cwd: ".", invalidate() {}, isPartial: true, isError: false };
    const call = renderer.renderCall(args, theme, ctx);
    // Do not draw a running header: this check must not start a real animation timer.
    const result = { content: [{ type: "text", text: "first\nsecond\nthird\nfourth\nfifth" }] };
    renderer.renderResult(result, { expanded: false }, theme, ctx);
    assert.equal(ctx.state.finished, false);
    ctx.isPartial = false;
    ctx.durationMs = 420;
    const collapsed = renderer.renderResult(result, { expanded: false }, theme, ctx);
    assert.equal(ctx.state.finished, true);
    assert.equal(ctx.state.error, false);
    assert.equal(ctx.state.meta, "420ms");
    assert.ok(call.render(100)[0].includes(title));
    assert.deepEqual(collapsed.render(100), [
      "▌   first", "▌   second", "▌   third", "▌   … +2 lines (ctrl+o to expand)",
    ]);
    const expanded = renderer.renderResult(result, { expanded: true }, theme, ctx);
    assert.deepEqual(expanded.render(100), ["▌   first", "▌   second", "▌   third", "▌   fourth", "▌   fifth"]);
    for (const width of [12, 40, 100]) {
      for (const row of [...call.render(width), ...expanded.render(width)]) {
        assert.ok(visibleWidth(row) <= width);
      }
    }
    ctx.isError = true;
    const error = renderer.renderResult({ content: [{ type: "text", text: "Request failed" }] }, { expanded: false }, theme, ctx);
    assert.equal(ctx.state.error, true);
    assert.deepEqual(error.render(100), ["▌   Request failed"]);
  });
}

test("partial search arguments and unsupported tools", () => {
  const renderer = resolve("web_search", () => undefined);
  const ctx = { args: {}, state: {}, cwd: ".", invalidate() {}, isPartial: false, isError: false };
  const call = renderer.renderCall({}, theme, ctx);
  renderer.renderResult({ content: [] }, { expanded: false }, theme, ctx);
  assert.ok(call.render(40)[0].includes("web_search"));
  const fallback = {};
  assert.equal(resolve("unknown", () => fallback), fallback);
});
