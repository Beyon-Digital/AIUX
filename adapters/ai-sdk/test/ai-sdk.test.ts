import { describe, expect, it } from "vitest";

import type { AdapterIssue } from "@beyond-digital/aiux-transport-js";

import type { AiuxEvent } from "../../shared/src/index";
import { createEventValidator } from "../../shared/src/testing";
import {
  createAiSdkAdapter,
  mapAiSdkPart,
  type AiSdkStreamPart,
} from "../src/index";
import { createEventFactory } from "@beyond-digital/aiux-transport-js";

const validator = createEventValidator();

const target = { runId: "r1", messageId: "m1", partId: "p1" };

const collect = async (
  parts: AiSdkStreamPart[],
): Promise<{ events: AiuxEvent[]; issues: AdapterIssue[] }> => {
  const issues: AdapterIssue[] = [];
  async function* stream() {
    for (const p of parts) yield p;
  }
  const adapter = createAiSdkAdapter(stream(), {
    sessionId: "s1",
    target,
    onIssue: (i) => issues.push(i),
  });
  const events: AiuxEvent[] = [];
  for await (const batch of adapter) events.push(...batch);
  for (const e of events) validator.assertValid(e);
  return { events, issues };
};

describe("createAiSdkAdapter", () => {
  it("maps v4 fullStream parts to the AIUX lifecycle", async () => {
    const { events, issues } = await collect([
      { type: "text-delta", textDelta: "Hello, " },
      { type: "text-delta", textDelta: "world" },
      {
        type: "tool-call",
        toolCallId: "tc1",
        toolName: "search",
        args: { q: "aiux" },
      },
      {
        type: "tool-result",
        toolCallId: "tc1",
        result: { hits: 2 },
      },
      { type: "finish", finishReason: "stop" },
    ]);
    expect(events.map((e) => e.type)).toEqual([
      "text.delta",
      "text.delta",
      "tool.started",
      "tool.completed",
      "run.completed",
    ]);
    expect(events[0]!.payload).toMatchObject({
      messageId: "m1",
      partId: "p1",
      delta: "Hello, ",
    });
    expect(events[2]!.payload).toMatchObject({
      tool: { id: "tc1", name: "search", status: "running", input: { q: "aiux" } },
    });
    expect(events[3]!.payload).toMatchObject({ toolId: "tc1", result: { hits: 2 } });
    expect(events[4]!.payload).toMatchObject({
      runId: "r1",
      result: { finishReason: "stop" },
    });
    // sequences are contiguous and ids unique
    expect(events.map((e) => e.sequence)).toEqual([0, 1, 2, 3, 4]);
    expect(new Set(events.map((e) => e.eventId)).size).toBe(5);
    expect(issues).toHaveLength(0);
  });

  it("maps v5 UIMessageChunk tool parts", async () => {
    const { events } = await collect([
      { type: "text-delta", delta: "hi" },
      { type: "tool-input-start", toolCallId: "t9", toolName: "fetch" },
      {
        type: "tool-input-available",
        toolCallId: "t9",
        toolName: "fetch",
        input: { url: "https://a" },
      },
      { type: "tool-output-available", toolCallId: "t9", output: "ok" },
      { type: "finish" },
    ]);
    expect(events.map((e) => e.type)).toEqual([
      "text.delta",
      "tool.started",
      "tool.completed",
      "run.completed",
    ]);
    // tool-input-start must not double-emit tool.started — the reducer
    // rejects the second start for the same tool id; the single start
    // carries the completed input from tool-input-available.
    const started = events.find((e) => e.type === "tool.started")!;
    expect((started.payload as { tool: { input: unknown } }).tool.input).toEqual(
      { url: "https://a" },
    );
  });

  it("maps error parts to run.failed with a schema-valid AiuxError", async () => {
    const { events } = await collect([
      { type: "text-delta", delta: "partial" },
      { type: "error", error: new Error("provider blew up") },
    ]);
    expect(events.map((e) => e.type)).toEqual(["text.delta", "run.failed"]);
    expect(events[1]!.payload).toMatchObject({
      runId: "r1",
      error: { code: "stream_error", message: "provider blew up" },
    });
  });

  it("maps abort to run.cancelled", async () => {
    const { events } = await collect([{ type: "abort", reason: "user stop" }]);
    expect(events[0]!.type).toBe("run.cancelled");
    expect(events[0]!.payload).toMatchObject({ runId: "r1", reason: "user stop" });
  });

  it("reports (and skips) unmapped part types without throwing", async () => {
    const { events, issues } = await collect([
      { type: "start" },
      { type: "source-document", sourceId: "d1" },
      { type: "text-delta", delta: "visible" },
      { type: "finish" },
    ]);
    expect(events.map((e) => e.type)).toEqual(["text.delta", "run.completed"]);
    expect(issues).toEqual([
      expect.objectContaining({ kind: "unhandled", reason: "no-protocol-event" }),
      expect.objectContaining({ kind: "unhandled", reason: "unhandled-part" }),
    ]);
  });

  it("stops the stream after a terminal event", async () => {
    const { events } = await collect([
      { type: "finish" },
      { type: "text-delta", delta: "late" },
    ]);
    expect(events.map((e) => e.type)).toEqual(["run.completed"]);
  });
});

describe("reasoning", () => {
  it("maps reasoning-start/delta/end to a reasoning part", async () => {
    const { events, issues } = await collect([
      { type: "reasoning-start", id: "0" },
      { type: "reasoning-delta", id: "0", delta: "Let me " },
      { type: "reasoning-delta", id: "0", text: "think." },
      { type: "reasoning-end", id: "0" },
      { type: "finish" },
    ]);
    expect(events.map((e) => e.type)).toEqual([
      "part.added",
      "text.delta",
      "text.delta",
      "part.updated",
      "run.completed",
    ]);
    expect(events[0]!.payload).toMatchObject({
      messageId: "m1",
      part: { type: "reasoning", id: "reasoning-0", text: "", state: "streaming" },
    });
    expect(events[1]!.payload).toMatchObject({
      messageId: "m1",
      partId: "reasoning-0",
      delta: "Let me ",
    });
    expect(events[3]!.payload).toMatchObject({
      partId: "reasoning-0",
      part: { type: "reasoning", id: "reasoning-0", text: "Let me think.", state: "done" },
    });
    expect(issues).toHaveLength(0);
  });

  it("mints a distinct part when a block id is reused by a later step", async () => {
    const { events } = await collect([
      { type: "reasoning-start", id: "0" },
      { type: "reasoning-end", id: "0" },
      { type: "reasoning-start", id: "0" },
      { type: "reasoning-delta", id: "0", delta: "again" },
      { type: "reasoning-end", id: "0" },
    ]);
    const added = events.filter((e) => e.type === "part.added");
    expect(added.map((e) => (e.payload as { part: { id: string } }).part.id)).toEqual([
      "reasoning-0",
      "reasoning-0-2",
    ]);
    expect(events.at(-1)!.payload).toMatchObject({
      partId: "reasoning-0-2",
      part: { text: "again" },
    });
  });

  it("opens the part when a delta arrives without a start", async () => {
    const { events } = await collect([
      { type: "reasoning-delta", id: "r", delta: "hmm" },
      { type: "reasoning-end", id: "r" },
    ]);
    expect(events.map((e) => e.type)).toEqual(["part.added", "text.delta", "part.updated"]);
  });

  it.each([{ type: "finish" }, { type: "abort" }, { type: "error", error: "x" }])(
    "seals open reasoning before a $type part",
    async (terminal) => {
      const { events } = await collect([
        { type: "reasoning-delta", id: "r", delta: "half" },
        terminal,
      ]);
      expect(events.map((e) => e.type).slice(0, 3)).toEqual([
        "part.added",
        "text.delta",
        "part.updated",
      ]);
      expect(events[2]!.payload).toMatchObject({ part: { text: "half", state: "done" } });
      expect(events.map((e) => e.sequence)).toEqual([0, 1, 2, 3]);
    },
  );

  it("seals open reasoning when the stream ends without a terminal part", async () => {
    const { events } = await collect([{ type: "reasoning-start", id: "r" }]);
    expect(events.map((e) => e.type)).toEqual(["part.added", "part.updated"]);
  });

  it("reports empty deltas and unknown ends without emitting", async () => {
    const { events, issues } = await collect([
      { type: "reasoning-delta", id: "r", delta: "" },
      { type: "reasoning-end", id: "r" },
    ]);
    expect(events).toHaveLength(0);
    expect(issues.map((i) => i.reason)).toEqual(["missing-delta", "unknown-reasoning"]);
  });

  it("keeps state across standalone mapAiSdkPart calls", () => {
    const factory = createEventFactory("s3");
    const map = (part: AiSdkStreamPart) =>
      mapAiSdkPart(part, factory, target, () => undefined);
    map({ type: "reasoning-start", id: "a" });
    map({ type: "reasoning-delta", id: "a", delta: "kept" });
    const [done] = map({ type: "reasoning-end", id: "a" });
    expect(done!.payload).toMatchObject({ part: { text: "kept", state: "done" } });
  });
});

describe("sources", () => {
  it("maps source-url to a citation part once per source", async () => {
    const source = {
      type: "source-url",
      sourceId: "src-1",
      url: "https://example.com/a",
      title: "A",
    };
    const { events, issues } = await collect([
      source,
      source,
      { type: "source-url", sourceId: "src-1", url: "https://example.com/b" },
      { type: "source-url", sourceId: "src-2" },
    ]);
    expect(events.map((e) => e.type)).toEqual(["part.added", "part.added"]);
    expect(events[0]!.payload).toMatchObject({
      messageId: "m1",
      part: {
        type: "citation",
        id: "source-src-1",
        citation: { id: "src-1", uri: "https://example.com/a", title: "A" },
      },
    });
    expect(events[1]!.payload).toMatchObject({
      part: { id: "source-src-1-2", citation: { uri: "https://example.com/b" } },
    });
    expect(issues.map((i) => i.reason)).toEqual(["duplicate-source", "missing-url"]);
  });
});

describe("mapAiSdkPart", () => {
  it("is usable standalone for custom pipelines", () => {
    const factory = createEventFactory("s2", { now: () => "2026-01-01T00:00:00Z" });
    const issues: AdapterIssue[] = [];
    const [event] = mapAiSdkPart(
      { type: "tool-call", toolCallId: "x", toolName: "n", args: {} },
      factory,
      target,
      (i) => issues.push(i),
    );
    validator.assertValid(event!);
    expect(event!.type).toBe("tool.started");
  });
});
