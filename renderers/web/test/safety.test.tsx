/** Untrusted content: images, literal text, event targets and approvals. */
import type { ChatData, ChatPartData } from "@beyond-digital/aiux-protocol-types/elements";
import { fireEvent, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { renderToString } from "react-dom/server";
import { beforeAll, describe, expect, it, vi } from "vitest";
import { AIConversation } from "../src/AIConversation.jsx";
import { ChatView } from "../src/elements/chat.js";
import { Response } from "../src/elements/markdown.js";
import { MessageView } from "../src/elements/message.js";
import { toChatData } from "../src/mapping.js";
import { AiuxMarkdown } from "../src/markdown.jsx";
import { PartView } from "../src/parts.jsx";
import type { AiuxPart, AiuxSnapshot, Approval, Message } from "../src/types.js";
import { renderWithContext, stubSession } from "./helpers.jsx";

beforeAll(() => {
  // jsdom has no layout; Radix and the message scroller need these.
  class Observer {
    observe() {}
    unobserve() {}
    disconnect() {}
    takeRecords() {
      return [];
    }
  }
  vi.stubGlobal("ResizeObserver", Observer);
  vi.stubGlobal("IntersectionObserver", Observer);
  Element.prototype.scrollTo = () => {};
});

const URL_ = "https://evil.test/pixel.png";
const IMAGES = [
  `![a chart](${URL_})`,
  `![](${URL_})`,
  `![by reference][r]\n\n[r]: ${URL_}`,
  `[![linked](${URL_})](https://example.com/)`,
  `<img src="${URL_}"> <picture><source srcset="${URL_}"></picture>`,
  "![inline data](data:image/png;base64,AAAA)",
  `| t |\n|---|\n| ![in a table](${URL_}) |`,
].join("\n\n");

const LOADERS = "img, picture, source, video, iframe, link, [src], [srcset]";

function expectNothingLoads(html: string) {
  // Parsed, because raw HTML in the source survives as inert, escaped text.
  const parsed = new DOMParser().parseFromString(html, "text/html");
  expect(parsed.querySelector(LOADERS)).toBeNull();
  expect(html).not.toMatch(/<(img|picture|source|link)\b|rel="preload"/i);
}

describe("markdown images are never loaded", () => {
  const renderers = {
    Response: <Response>{IMAGES}</Response>,
    "streaming Response": <Response streaming>{IMAGES}</Response>,
    AiuxMarkdown: <AiuxMarkdown source={IMAGES} />,
  };

  it.each(Object.entries(renderers))("%s emits no img or preload link", (_, ui) => {
    const { container, baseElement } = render(ui);
    expect(container.querySelector(LOADERS)).toBeNull();
    expect(baseElement.ownerDocument.querySelector('link[rel="preload"], img')).toBeNull();
    expect(container).toHaveTextContent("a chart");
    // Server rendering is where React adds image preload links.
    expectNothingLoads(renderToString(ui));
  });

  it("offers the alt text as a link that only emits aiux.link.open", () => {
    const onEvent = vi.fn();
    render(<Response onEvent={onEvent}>{`![a chart](${URL_})\n\n![](${URL_})`}</Response>);
    const link = screen.getByRole("link", { name: "a chart" });
    expect(link).not.toHaveAttribute("href");
    expect(screen.getByRole("link", { name: "Image" })).toBeInTheDocument();
    fireEvent.click(link);
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.link.open", payload: { url: URL_ } }],
    ]);
  });

  it("does not nest a control inside a link", () => {
    const { container } = render(
      <Response>{`[![linked](${URL_})](https://example.com/)`}</Response>,
    );
    expect(screen.getByRole("link", { name: "linked" }).tagName).toBe("A");
    expect(container.querySelector("a button")).toBeNull();
  });

  it("keeps Streamdown's URL hardening", () => {
    const { container } = render(
      <Response>{"[bad](javascript:alert(1)) ![worse](javascript:alert(1))"}</Response>,
    );
    expect(container.innerHTML).not.toContain("javascript:");
    expect(screen.queryByRole("link")).not.toBeInTheDocument();
    expect(container).toHaveTextContent("[Image blocked: worse]");
  });

  it("emits from the legacy renderer with the part it belongs to", () => {
    const onAction = vi.fn();
    renderWithContext(
      <PartView
        part={{ id: "p1", type: "markdown", markdown: `![a chart](${URL_})` }}
        messageId="m1"
      />,
      { onAction },
    );
    fireEvent.click(screen.getByRole("link", { name: "a chart" }));
    expect(onAction.mock.calls).toEqual([
      [{ id: "aiux.link.open", payload: { url: URL_, messageId: "m1", partId: "p1" } }],
    ]);
  });
});

const MARKDOWN = `**bold** [site](https://example.com) ![a chart](${URL_})`;

describe("literal text", () => {
  const draw = (message: Message) =>
    render(<AIConversation session={stubSession({ messages: [message] })} />);

  const expectLiteral = (container: HTMLElement) => {
    expect(container.querySelector('[data-slot="literal-text"]')).toHaveTextContent(MARKDOWN);
    expect(container.querySelector("strong, img")).toBeNull();
    expect(screen.queryByRole("link")).not.toBeInTheDocument();
  };

  it("shows a text part as written, even from the assistant", () => {
    const { container } = draw({
      id: "m",
      role: "assistant",
      parts: [{ id: "p", type: "text", text: MARKDOWN }],
    });
    expectLiteral(container);
  });

  it.each(["user", "system", "tool"] as const)("shows %s markdown as written", (role) => {
    const { container } = draw({
      id: "m",
      role,
      parts: [{ id: "p", type: "markdown", markdown: MARKDOWN }],
    });
    expectLiteral(container);
  });

  it("still fences a code part from a tool", () => {
    const { container } = draw({
      id: "m",
      role: "tool",
      parts: [{ id: "p", type: "code", code: MARKDOWN }],
    });
    expect(container.querySelector('[data-slot="code-block"]')).toHaveTextContent(MARKDOWN);
    expect(container).not.toHaveTextContent("```");
  });

  it.each(["user", "system", "tool"])("ChatView and MessageView keep %s text", (role) => {
    const message = { id: "m", role: role as "user", text: MARKDOWN };
    const chat = render(<ChatView data={{ messages: [message] }} />);
    expectLiteral(chat.container);
    chat.unmount();
    expectLiteral(render(<MessageView data={message} />).container);
  });

  it("keeps assistant markdown", () => {
    draw({ id: "m", role: "assistant", parts: [{ id: "p", type: "markdown", markdown: "**b**" }] });
    expect(screen.getByText("b").tagName).toBe("STRONG");
  });
});

describe("part events name their message and part", () => {
  const parts: ChatPartData[] = [
    { type: "checkpoint", id: "c", label: "Saved" },
    { type: "confirmation", id: "ap", title: "Go?", state: "approval-requested" },
    { type: "file-tree", id: "f", entries: [{ path: "a.ts", kind: "file" }] },
    { type: "tool", id: "t", name: "rm", state: "approval-requested" },
    { type: "text", id: "x", text: `[site](https://example.com/) ![a chart](${URL_})` },
    { type: "suggestion", id: "g", suggestions: [{ id: "g1", label: "Next" }] },
  ];

  it("adds messageId and partId in ChatView", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    const data: ChatData = { messages: [{ id: "m", role: "assistant", parts }] };
    render(<ChatView data={data} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Restore" }));
    for (const group of ["Go?", "Run rm?"]) {
      const row = within(screen.getByRole("group", { name: group }));
      await user.click(row.getByRole("button", { name: "Approve" }));
    }
    await user.click(screen.getByText("a.ts"));
    await user.click(screen.getByRole("link", { name: "site" }));
    await user.click(screen.getByRole("link", { name: "a chart" }));
    await user.click(screen.getByRole("button", { name: "Next" }));

    expect(
      onEvent.mock.calls.map(([e]) => [e.action, e.payload.messageId, e.payload.partId]),
    ).toEqual([
      ["aiux.checkpoint.restore", "m", "c"],
      ["aiux.approval.resolve", "m", "ap"],
      ["aiux.approval.resolve", "m", "t"],
      ["aiux.file.select", "m", "f"],
      ["aiux.link.open", "m", "x"],
      ["aiux.link.open", "m", "x"],
      ["aiux.suggestion.select", "m", "g"],
    ]);
  });

  it("adds them for suggestions in AIConversation", () => {
    const onAction = vi.fn();
    render(
      <AIConversation
        onAction={onAction}
        session={stubSession({
          messages: [
            {
              id: "m",
              role: "assistant",
              parts: [{ id: "g", type: "suggestions", items: [{ id: "g1", label: "Next" }] }],
            },
          ],
        })}
      />,
    );
    fireEvent.click(screen.getByRole("button", { name: "Next" }));
    expect(onAction.mock.calls[0]![0].payload).toMatchObject({ messageId: "m", partId: "g" });
  });
});

describe("one approval is drawn once", () => {
  const approval: Approval = { id: "a1", toolId: "t1", prompt: "Run it?", status: "requested" };
  const tool: AiuxPart = { id: "pt", type: "tool", toolId: "t1" };
  const ref: AiuxPart = { id: "pa", type: "approval", approvalId: "a1" };
  const message = (id: string, ...parts: AiuxPart[]): Message => ({
    id,
    role: "assistant",
    parts,
  });
  const second: Approval = { ...approval, id: "a2", prompt: "Again?" };

  const cases: [string, Message[], Approval[]][] = [
    ["a tool named by two messages", [message("m1", tool), message("m2", tool)], [approval]],
    ["an approval named by two messages", [message("m1", ref), message("m2", ref)], [approval]],
    ["both, split over messages", [message("m1", ref), message("m2", tool, ref)], [approval]],
    ["a loose approval named twice", [message("m1", ref), message("m2", ref)], [
      { id: "a1", prompt: "Run it?", status: "requested" },
    ]],
    ["activity with a repeated entry", [], [approval, approval]],
    ["two approvals on one tool", [message("m1", tool, ref)], [
      approval,
      second,
    ]],
  ];

  it.each(cases)("with %s", async (_, messages, approvals) => {
    const user = userEvent.setup();
    const onAction = vi.fn();
    const snapshot: AiuxSnapshot = {
      messages,
      approvals,
      tools: [{ id: "t1", name: "shell", status: "running", input: { cmd: "ls" } }],
    };
    const data = toChatData(snapshot);
    const ids = [...data.messages.flatMap((m) => m.parts), ...data.activity].flatMap((p) =>
      p.type === "tool" ? (p.approval ? [p.approval.id] : []) : p.type === "confirmation" ? [p.id] : [],
    );
    expect(ids.sort()).toEqual([...new Set(approvals.map((a) => a.id))]);

    render(<AIConversation session={stubSession(snapshot)} onAction={onAction} />);
    const buttons = screen.getAllByRole("button", { name: "Approve" });
    expect(buttons).toHaveLength(ids.length);
    for (const button of buttons) {
      await user.click(button);
      await user.click(button);
    }
    expect(onAction.mock.calls.map(([a]) => a.payload.approvalId).sort()).toEqual(ids);
    // A pending request for a known tool always names it and shows its input.
    if (approvals[0]!.toolId) {
      expect(screen.getAllByText("Tool: shell")).toHaveLength(ids.length);
      expect(screen.getAllByLabelText("Input")).toHaveLength(ids.length);
    }
  });
});
