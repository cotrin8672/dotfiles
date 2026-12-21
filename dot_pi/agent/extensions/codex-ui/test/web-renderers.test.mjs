import assert from "node:assert/strict";
import { test } from "node:test";
import { visibleWidth } from "@earendil-works/pi-tui";
import tools from "../tools.ts";

let resolve, messageRenderer;
tools({
  registerToolRenderer: (resolver) => { resolve = resolver; },
  registerMessageRenderer: (type, renderer) => { messageRenderer = { type, renderer }; },
});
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
  const unknown = resolve("unknown", () => undefined);
  assert.equal(unknown.renderShell, "self");
  const args = { foo: "bar baz", n: 2 };
  const uctx = { args, state: {}, cwd: ".", invalidate() {}, isPartial: false, isError: false, durationMs: 420 };
  const ucall = unknown.renderCall(args, theme, uctx);
  assert.ok(ucall.render(100)[0].includes("unknown foo=bar baz n=2"));
  const ures = unknown.renderResult({ content: [{ type: "text", text: "a\nb" }] }, { expanded: false }, theme, uctx);
  assert.deepEqual(ures.render(100), ["▌   a", "▌   b"]);
  assert.equal(uctx.state.meta, "2 lines · 420ms");
});

test("powershell shares the bash row renderer", () => {
  const renderer = resolve("powershell", () => undefined);
  const args = { command: "Get-ChildItem" };
  const ctx = { args, state: {}, cwd: ".", invalidate() {}, isPartial: false, isError: false, durationMs: 50 };
  const call = renderer.renderCall(args, theme, ctx);
  renderer.renderResult({ content: [{ type: "text", text: "a\nb" }] }, { expanded: false }, theme, ctx);
  assert.ok(call.render(80)[0].includes("powershell Get-ChildItem"));
  assert.equal(ctx.state.meta, "2 lines · 50ms");
});

test("harness.shell.v1 notice draws as a bash row with expanded output", () => {
  assert.equal(messageRenderer.type, "harness.shell.v1");
  const text = "completed (exitCode 0): job-1 after 1500ms\ncommand: sleep 1.5\nlog: /tmp/job-1.log\n\nline one\nline two";
  const collapsed = messageRenderer.renderer({ content: text }, { expanded: false }, theme).render(120);
  assert.ok(collapsed[0].includes("bash sleep 1.5"));
  assert.ok(collapsed[0].includes("exit 0"));
  assert.ok(collapsed[0].includes("2 lines"));
  assert.ok(collapsed[0].includes("1.5s"));
  assert.deepEqual(collapsed.slice(1), ["▌   line one", "▌   line two"]);

  const cancelled = "cancelled (exitCode none): job-2 after 20ms\ncommand: sleep 9\nlog: /tmp/job-2.log\n\n1\n2\n3\n4";
  const rows = messageRenderer.renderer({ content: cancelled }, { expanded: false }, theme).render(120);
  assert.ok(rows[0].includes("cancelled"));
  assert.deepEqual(rows.slice(1), ["▌   1", "▌   2", "▌   3", "▌   … +1 lines (ctrl+o to expand)"]);

  const expanded = messageRenderer.renderer({ content: text }, { expanded: true }, theme).render(120);
  assert.deepEqual(expanded.slice(1), ["▌   line one", "▌   line two"]);
});
