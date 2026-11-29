/** Pure mapper: snapshot → element data, every protocol part kind. */
import { describe, expect, it } from "vitest";
import {
  toChatData,
  type AiuxChatPartData,
} from "../src/mapping.js";
import type {
  AiuxPart,
  AiuxSnapshot,
  Approval,
  StepsPart,
  Tool,
} from "../src/types.js";

const snapshot = (
  parts: AiuxPart[],
  extra: Partial<AiuxSnapshot> = {},
): AiuxSnapshot => ({
  messages: [{ id: "m1", role: "assistant", status: "complete", parts }],
  ...extra,
});

const first = (data: ReturnType<typeof toChatData>) => data.messages[0]!;

const parts = (
  list: AiuxPart[],
  extra: Partial<AiuxSnapshot> = {},
): AiuxChatPartData[] => first(toChatData(snapshot(list, extra))).parts;

const tool = (patch: Partial<Tool> = {}): Tool => ({
  id: "t1",
  name: "search",
  status: "running",
  ...patch,
});

const approval = (patch: Partial<Approval> = {}): Approval => ({
  id: "a1",
  toolId: "t1",
  prompt: "Run search?",
  status: "requested",
  ...patch,
});

const toolRef: AiuxPart = { id: "p1", type: "tool", toolId: "t1" };

describe("text-like parts", () => {
  it("maps text and markdown to text", () => {
    expect(
      parts([
        { id: "p1", type: "text", text: "plain" },
        { id: "p2", type: "markdown", markdown: "**bold**" },
      ]),
    ).toEqual([
      { type: "text", id: "p1", text: "plain", literal: true },
      { type: "text", id: "p2", text: "**bold**" },
    ]);
  });

  it("fences code with a fence longer than any inside it", () => {
    expect(
      parts([
        { id: "p1", type: "code", code: "a ``` b\n", language: "md" },
        { id: "p2", type: "code", code: "x" },
      ]),
    ).toEqual([
      { type: "text", id: "p1", text: "````md\na ``` b\n````" },
      { type: "text", id: "p2", text: "```\nx\n```" },
    ]);
  });
});

describe("image and attachment parts", () => {
  it("become message attachments with mediaType and url", () => {
    const message = first(
      toChatData(
        snapshot([
          {
            id: "p1",
            type: "image",
            attachment: { name: "a.png", uri: "https://x.test/a.png" },
          },
          {
            id: "p2",
            type: "attachment",
            attachment: {
              id: "f1",
              name: "r.pdf",
              mimeType: "application/pdf",
              uri: "aiux://files/r",
              sizeBytes: 10,
              state: "uploading",
              progress: 0.5,
            },
          },
        ]),
      ),
    );
    expect(message.parts).toEqual([]);
    expect(message.attachments).toEqual([
      {
        id: "p1",
        name: "a.png",
        mediaType: "image/*",
        url: "https://x.test/a.png",
      },
      {
        id: "f1",
        name: "r.pdf",
        mediaType: "application/pdf",
        url: "aiux://files/r",
        sizeBytes: 10,
        state: "uploading",
        progress: 0.5,
      },
    ]);
  });

  it("drops unsafe urls", () => {
    const message = first(
      toChatData(
        snapshot([
          {
            id: "p1",
            type: "image",
            attachment: { uri: "javascript:alert(1)" },
          },
          {
            id: "p2",
            type: "attachment",
            attachment: { uri: "data:text/html,x", errorText: "nope" },
          },
        ]),
      ),
    );
    expect(message.attachments).toEqual([
      { id: "p1", name: "Image", mediaType: "image/*" },
      { id: "p2", name: "Attachment", errorText: "nope" },
    ]);
  });
});

describe("citation parts", () => {
  const cite = (id: string, uri?: string): AiuxPart => ({
    id: `p-${id}`,
    type: "citation",
    citation: { id, ...(uri ? { uri } : {}), snippet: "q" },
  });

  it("groups consecutive citations, dedupes by url and rewrites links", () => {
    expect(
      parts([
        {
          id: "p0",
          type: "markdown",
          markdown: "See [1](aiux-cite:c1) and [2](aiux-cite:c2).",
        },
        cite("c1", "https://a.test"),
        cite("c2", "https://a.test"),
        cite("c3", "https://b.test"),
        { id: "p9", type: "text", text: "next" },
        cite("c4", "https://a.test"),
      ]),
    ).toEqual([
      {
        type: "text",
        id: "p0",
        text: "See [1](aiux-cite:c1) and [2](aiux-cite:c1).",
      },
      {
        type: "sources",
        id: "p-c1",
        sources: [
          { id: "c1", url: "https://a.test", quote: "q" },
          { id: "c3", url: "https://b.test", quote: "q" },
        ],
      },
      { type: "text", id: "p9", text: "next", literal: true },
      {
        type: "sources",
        id: "p-c4",
        sources: [{ id: "c4", url: "https://a.test", quote: "q" }],
      },
    ]);
  });

  it("keeps citations without a usable link, each with a title", () => {
    expect(
      parts([cite("c1"), cite("c2", "javascript:alert(1)")]),
    ).toEqual([
      {
        type: "sources",
        id: "p-c1",
        sources: [
          { id: "c1", url: "", title: "Source", quote: "q" },
          { id: "c2", url: "", title: "Source", quote: "q" },
        ],
      },
    ]);
  });
});

describe("tool and approval parts", () => {
  const state = (t: Partial<Tool>, a?: Partial<Approval>) => {
    const [part] = parts([toolRef], {
      tools: [tool(t)],
      approvals: a ? [approval(a)] : [],
    });
    return part?.type === "tool" ? part.state : undefined;
  };

  it.each([
    [{ status: "running" }, undefined, "input-streaming"],
    [{ status: "running", input: { q: 1 } }, undefined, "input-available"],
    [{ status: "completed" }, undefined, "output-available"],
    [{ status: "failed" }, undefined, "output-error"],
    [{ status: "completed" }, { status: "requested" }, "approval-requested"],
    [{ status: "running" }, { status: "rejected" }, "output-denied"],
    [{ status: "failed" }, { status: "expired" }, "output-denied"],
    [{ status: "running" }, { status: "approved" }, "approval-responded"],
    [{ status: "completed" }, { status: "approved" }, "output-available"],
    [{ status: "failed" }, { status: "executed" }, "output-error"],
  ] as const)("tool %o with approval %o is %s", (t, a, expected) => {
    expect(state(t, a)).toBe(expected);
  });

  it("carries input, output, error, approval and streaming", () => {
    const [part] = parts([toolRef], {
      tools: [
        tool({
          status: "failed",
          input: { q: 1 },
          result: "partial",
          error: { code: "x", message: "boom" },
        }),
      ],
      runs: [{ id: "r1", status: "failed" }],
    });
    expect(part).toEqual({
      type: "tool",
      id: "t1",
      name: "search",
      state: "output-error",
      input: { q: 1 },
      output: "partial",
      errorText: "boom",
      streaming: false,
    });
  });

  it("shows running progress after the tool", () => {
    const list = parts([toolRef], {
      tools: [tool({ progress: { current: 1, total: 2 } })],
    });
    expect(list.map((p) => p.type)).toEqual(["tool", "aiux"]);
  });

  it("folds an approval into its tool, once", () => {
    const list = parts(
      [toolRef, { id: "p2", type: "approval", approvalId: "a1" }],
      {
        tools: [tool()],
        approvals: [
          approval({ description: "Reads files", action: { id: "fs.read" } }),
        ],
      },
    );
    expect(list).toHaveLength(1);
    expect(list[0]).toMatchObject({
      state: "approval-requested",
      approval: {
        id: "a1",
        title: "Run search?",
        description: "Reads files · Runs fs.read on approval",
      },
    });
  });

  it("shows the tool where a pending approval was placed without it", () => {
    const data = toChatData(
      snapshot([{ id: "p2", type: "approval", approvalId: "a1" }], {
        tools: [tool({ input: { q: 1 } })],
        approvals: [approval()],
      }),
    );
    expect(first(data).parts).toEqual([
      {
        type: "tool",
        id: "t1:a1",
        name: "search",
        state: "approval-requested",
        input: { q: 1 },
        approval: { id: "a1", title: "Run search?" },
      },
    ]);
    // The unreferenced tool is not drawn a second time.
    expect(data.activity).toEqual([]);
  });

  it("shows the action payload as the input of an approval with no tool", () => {
    const data = toChatData({
      approvals: [
        approval({
          action: { id: "fs.delete", payload: { path: "/tmp/cache" } },
        }),
      ],
    });
    expect(data.activity).toMatchObject([
      {
        type: "confirmation",
        id: "a1",
        state: "approval-requested",
        input: { path: "/tmp/cache" },
      },
    ]);
    expect(data.activity[0]).not.toHaveProperty("toolName");
  });

  it("omits the input for an empty payload", () => {
    const data = toChatData({
      approvals: [approval({ action: { id: "fs.read", payload: {} } })],
    });
    expect(data.activity[0]).toMatchObject({ type: "confirmation" });
    expect(data.activity[0]).not.toHaveProperty("input");
  });

  it("keeps a resolved approval placed without its tool as a confirmation", () => {
    const data = toChatData(
      snapshot([{ id: "p2", type: "approval", approvalId: "a1" }], {
        tools: [tool()],
        approvals: [approval({ status: "rejected" })],
      }),
    );
    expect(first(data).parts).toMatchObject([
      { type: "confirmation", id: "a1", state: "output-denied" },
    ]);
    expect(data.activity).toMatchObject([{ type: "tool", id: "t1" }]);
  });

  it.each([
    ["approved", "output-available", true, undefined],
    ["executed", "output-available", true, undefined],
    ["rejected", "output-denied", false, undefined],
    ["expired", "output-denied", false, "Expired"],
  ] as const)("resolved approval %s", (status, expected, approved, resolvedLabel) => {
    const data = toChatData({ approvals: [{ id: "a1", prompt: "Run search?", status }] });
    expect(data.activity).toEqual([
      {
        type: "confirmation",
        id: "a1",
        title: "Run search?",
        state: expected,
        approved,
        ...(resolvedLabel ? { resolvedLabel } : {}),
      },
    ]);
  });
});

describe("passthrough parts", () => {
  const list: AiuxPart[] = [
    { id: "p1", type: "artifact", artifactId: "ar1" },
    { id: "p2", type: "status", text: "ok" },
    { id: "p3", type: "progress", progress: { current: 1 } },
    { id: "p4", type: "surface", surfaceId: "s1" },
    { id: "p5", type: "error", error: { code: "x", message: "y" } },
    { id: "p6", type: "tool", toolId: "missing" },
    { id: "p7", type: "approval", approvalId: "missing" },
    { id: "p8", type: "future" } as unknown as AiuxPart,
    { id: "p9", type: "steps", variant: "future", items: [] } as unknown as AiuxPart,
  ];

  it("keeps kinds without an element, in order", () => {
    expect(parts(list)).toEqual(
      list.map((part) => ({ type: "aiux", id: part.id, part })),
    );
  });
});

describe("protocol 0.2 parts", () => {
  it("maps reasoning state to streaming", () => {
    expect(
      parts([
        { id: "p1", type: "reasoning", text: "a", state: "streaming" },
        { id: "p2", type: "reasoning", text: "b", state: "done", durationMs: 5 },
      ]),
    ).toEqual([
      { type: "reasoning", id: "p1", text: "a", streaming: true },
      {
        type: "reasoning",
        id: "p2",
        text: "b",
        streaming: false,
        durationMs: 5,
      },
    ]);
  });

  const steps = (patch: Partial<StepsPart>): StepsPart => ({
    id: "s",
    type: "steps",
    variant: "plan",
    items: [
      {
        id: "1",
        title: "One",
        status: "complete",
        detail: "d",
        results: ["r"],
        files: ["f"],
        icon: "file",
        items: [{ id: "1a", title: "Nested", status: "running" }],
      },
    ],
    ...patch,
  });

  it("chainOfThought", () => {
    expect(parts([steps({ variant: "chainOfThought" })])).toEqual([
      {
        type: "chain-of-thought",
        id: "s",
        running: true,
        steps: [
          {
            id: "1",
            title: "One",
            status: "complete",
            detail: "d",
            results: ["r"],
          },
          { id: "1a", title: "Nested", status: "running" },
        ],
      },
    ]);
  });

  it("plan", () => {
    expect(
      parts([steps({ title: "Ship", description: "x", status: "running" })]),
    ).toMatchObject([
      {
        type: "plan",
        title: "Ship",
        description: "x",
        streaming: true,
        steps: [{ id: "1", detail: "d" }, { id: "1a" }],
      },
    ]);
  });

  it("task", () => {
    expect(
      parts([steps({ variant: "task", status: "error" })]),
    ).toMatchObject([
      {
        type: "task",
        title: "Task",
        status: "error",
        items: [{ id: "1", icon: "file", files: ["f"] }, { id: "1a" }],
      },
    ]);
  });

  it("queue", () => {
    expect(
      parts([
        steps({
          variant: "queue",
          items: [
            { id: "1", title: "a", status: "running" },
            { id: "2", title: "b", status: "complete", detail: "d" },
            { id: "3", title: "c", status: "pending" },
            { id: "4", title: "e", status: "error", detail: "why" },
          ],
        }),
      ]),
    ).toEqual([
      {
        type: "queue",
        id: "s",
        streaming: true,
        items: [
          { id: "1", title: "a", status: "in_progress" },
          { id: "2", title: "b", status: "completed", description: "d" },
          { id: "3", title: "c", status: "pending" },
          {
            id: "4",
            title: "e",
            status: "pending",
            description: "Failed: why",
          },
        ],
      },
    ]);
  });

  it("subagent", () => {
    expect(
      parts([
        steps({
          variant: "subagent",
          title: "Researcher",
          status: "complete",
          model: "m",
          durationMs: 1,
          task: "t",
          tools: ["search"],
          output: "o",
        }),
      ]),
    ).toEqual([
      {
        type: "subagent",
        id: "s",
        name: "Researcher",
        status: "complete",
        model: "m",
        durationMs: 1,
        task: "t",
        tools: ["search"],
        output: "o",
        calls: [
          { id: "1", title: "One", status: "complete" },
          { id: "1a", title: "Nested", status: "running" },
        ],
      },
    ]);
  });

  it("checkpoint, suggestions, fileTree, stackTrace, terminal, testResults", () => {
    expect(
      parts([
        { id: "c", type: "checkpoint", label: "Before" },
        {
          id: "sg",
          type: "suggestions",
          items: [{ id: "1", label: "Explain", prompt: "Explain it" }],
        },
        {
          id: "f",
          type: "fileTree",
          entries: [{ path: "a", kind: "file" }],
          selectedPath: "a",
        },
        {
          id: "st",
          type: "stackTrace",
          errorType: "E",
          message: "m",
          frames: [{ file: "a.ts", line: 1, column: null as never }],
        },
        {
          id: "tm",
          type: "terminal",
          command: "ls",
          output: "a",
          status: "done",
          exitCode: 0,
        },
        {
          id: "tr",
          type: "testResults",
          durationMs: 2,
          suites: [{ name: "s", tests: [{ name: "t", status: "passed" }] }],
        },
      ]),
    ).toEqual([
      { type: "checkpoint", id: "c", label: "Before" },
      {
        type: "suggestion",
        id: "sg",
        suggestions: [{ id: "1", label: "Explain", prompt: "Explain it" }],
      },
      {
        type: "file-tree",
        id: "f",
        entries: [{ path: "a", kind: "file" }],
        selectedPath: "a",
      },
      {
        type: "stack-trace",
        id: "st",
        errorType: "E",
        message: "m",
        frames: [{ file: "a.ts", line: 1 }],
      },
      {
        type: "terminal",
        id: "tm",
        command: "ls",
        output: "a",
        status: "done",
        exitCode: 0,
      },
      {
        type: "test-results",
        id: "tr",
        durationMs: 2,
        suites: [{ name: "s", tests: [{ name: "t", status: "passed" }] }],
      },
    ]);
  });
});

describe("messages and chat state", () => {
  it("maps role, status and failure", () => {
    const data = toChatData({
      messages: [
        { id: "u", role: "user" },
        { id: "s", role: "system", status: "cancelled" },
        { id: "t", role: "tool", status: "failed" },
        { id: "a", role: "assistant", status: "streaming" },
      ],
    });
    expect(data.messages).toEqual([
      { id: "u", role: "user", parts: [] },
      {
        id: "s",
        role: "system",
        status: "cancelled",
        parts: [],
        header: "System",
        footer: "Stopped",
      },
      {
        id: "t",
        role: "assistant",
        status: "failed",
        parts: [],
        header: "Tool",
        errorText: "Response failed",
      },
      {
        id: "a",
        role: "assistant",
        status: "streaming",
        parts: [],
        streaming: true,
      },
    ]);
    expect(data.status).toBe("streaming");
  });

  it("derives status and attach capability", () => {
    expect(toChatData({ activeRunId: "r" }).status).toBe("streaming");
    expect(toChatData({ runs: [{ id: "r", status: "failed" }] }).status).toBe(
      "error",
    );
    expect(toChatData({}).input).toEqual({ status: "ready", canAttach: true });
    expect(
      toChatData({}, { capabilities: [{ id: "files.upload", enabled: false }] })
        .input.canAttach,
    ).toBe(false);
  });

  it("takes context from the latest run with usage", () => {
    const data = toChatData(
      snapshot([], {
        runs: [
          { id: "r1", status: "completed", usage: { maxTokens: 10 } },
          {
            id: "r2",
            status: "completed",
            usage: { inputTokens: 3, outputTokens: 2, maxTokens: 100 },
          },
          { id: "r3", status: "running" },
        ],
      }),
    );
    expect(first(data).parts).toEqual([
      {
        type: "context",
        id: "context-r2",
        usedTokens: 5,
        maxTokens: 100,
        inputTokens: 3,
        outputTokens: 2,
      },
    ]);
  });

  it("lists unreferenced entities as activity", () => {
    const data = toChatData({
      tools: [tool()],
      artifacts: [{ id: "ar", kind: "doc" }],
      surfaces: [{ id: "sf", root: { type: "text" } }],
    });
    expect(data.activity.map((p) => p.type)).toEqual(["tool", "aiux", "aiux"]);
  });

  it("does not mutate the snapshot", () => {
    const input = snapshot([
      { id: "p0", type: "text", text: "[2](aiux-cite:c2)" },
      { id: "p1", type: "citation", citation: { id: "c1", uri: "https://a" } },
      { id: "p2", type: "citation", citation: { id: "c2", uri: "https://a" } },
    ]);
    const copy = structuredClone(input);
    toChatData(input);
    expect(input).toEqual(copy);
  });
});

describe("stopped replies", () => {
  const list: AiuxPart[] = [
    { id: "r", type: "reasoning", state: "streaming", text: "Hmm" },
    {
      id: "cot",
      type: "steps",
      variant: "chainOfThought",
      status: "running",
      items: [{ id: "a", title: "A", status: "running" }],
    },
    { id: "plan", type: "steps", variant: "plan", items: [{ id: "a", title: "A", status: "running" }] },
    { id: "task", type: "steps", variant: "task", status: "running", items: [{ id: "a", title: "A", status: "running" }] },
    { id: "queue", type: "steps", variant: "queue", items: [{ id: "a", title: "A", status: "running" }] },
    { id: "sub", type: "steps", variant: "subagent", status: "running", items: [{ id: "a", title: "A", status: "running" }] },
    { id: "term", type: "terminal", command: "ls", output: "", status: "running" },
    { id: "tests", type: "testResults", suites: [{ name: "s", tests: [{ name: "t", status: "running" }] }] },
    toolRef,
  ];
  const map = (status: "cancelled" | "failed", extra: Partial<AiuxSnapshot> = {}) =>
    first(
      toChatData({
        messages: [{ id: "m1", role: "assistant", status, parts: list }],
        // Another reply is already running.
        activeRunId: "r2",
        tools: [tool({ input: { q: 1 }, progress: { current: 1, total: 2 } })],
        ...extra,
      }),
    ).parts;

  it.each(["cancelled", "failed"] as const)("keeps nothing spinning when %s", (status) => {
    const byId = new Map(map(status).map((p) => [p.id, p]));
    expect(byId.get("r")).toMatchObject({ streaming: false });
    expect(byId.get("cot")).toMatchObject({ running: false, steps: [{ status: "pending" }] });
    expect(byId.get("plan")).toMatchObject({ streaming: false, steps: [{ status: "pending" }] });
    expect(byId.get("task")).toMatchObject({ status: "pending", items: [{ status: "pending" }] });
    expect(byId.get("queue")).toMatchObject({ streaming: false, items: [{ status: "pending" }] });
    expect(byId.get("sub")).toMatchObject({ status: "pending", calls: [{ status: "pending" }] });
    expect(byId.get("term")).toMatchObject({ status: "error" });
    expect(byId.get("tests")).toMatchObject({ suites: [{ tests: [{ status: "skipped" }] }] });
    expect(byId.get("t1")).toMatchObject({ state: "input-available", streaming: false });
    // No meter follows the stopped call.
    expect(byId.has("t1-progress")).toBe(false);
  });

  it("stops an approved call and its confirmation", () => {
    const approved = approval({ status: "approved" });
    expect(map("cancelled", { approvals: [approved] }).find((p) => p.id === "t1")).toMatchObject({
      state: "input-available",
      streaming: false,
    });
    const alone = first(
      toChatData({
        messages: [
          { id: "m1", role: "assistant", status: "cancelled", parts: [{ id: "p", type: "approval", approvalId: "a1" }] },
        ],
        tools: [tool()],
        approvals: [{ ...approved, toolId: "t1" }],
      }),
    ).parts;
    expect(alone.map((p) => (p as { state?: string }).state)).not.toContain("approval-responded");
  });
});
