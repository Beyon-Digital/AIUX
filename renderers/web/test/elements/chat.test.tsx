import type { ChatData, ChatPartData } from "@beyond-digital/aiux-protocol-types/elements";
import { fireEvent, render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeAll, describe, expect, it, vi } from "vitest";
import {
  ChatView,
  getChatMessageParts,
  getChatPresentation,
  groupChatParts,
} from "../../src/elements/chat.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ChatData>("chat");

function fixture(name: string): ChatData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No chat fixture "${name}"`);
  return found.data;
}

const expected: Record<
  string,
  { rows: string[]; anchors: string[]; empty: boolean; thinking: boolean; submit: string }
> = {
  empty: { rows: [], anchors: [], empty: true, thinking: false, submit: "Send" },
  streaming: { rows: ["m1", "m2"], anchors: ["m1"], empty: false, thinking: true, submit: "Stop" },
  conversation: {
    rows: ["m1", "m2"],
    anchors: ["m1"],
    empty: false,
    thinking: false,
    submit: "Send",
  },
  error: { rows: ["m1", "m2"], anchors: ["m1"], empty: false, thinking: false, submit: "Send" },
  unicode: { rows: ["m1", "m2"], anchors: ["m1"], empty: false, thinking: false, submit: "Send" },
};

const all = (container: Element, selector: string) =>
  Array.from(container.querySelectorAll<HTMLElement>(selector));

const rows = (container: Element) => all(container, '[data-slot="message-scroller-item"]');

const row = (container: Element, id: string) => {
  const found = container.querySelector<HTMLElement>(`[data-message-id="${id}"]`);
  if (!found) throw new Error(`No row "${id}"`);
  return found;
};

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

describe("ChatView fixtures", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("renders $name", ({ name, data }) => {
    const want = expected[name]!;
    const { container } = render(<ChatView data={data} className="extra" />);

    expect(container.firstElementChild).toHaveClass("aie", "extra");
    expect(rows(container).map((el) => el.dataset.messageId)).toEqual(want.rows);
    expect(
      rows(container)
        .filter((el) => el.dataset.scrollAnchor === "true")
        .map((el) => el.dataset.messageId),
    ).toEqual(want.anchors);
    expect(container.querySelector('[data-slot="chat-empty"]') !== null).toBe(want.empty);
    expect(container.querySelector('[data-slot="chat-thinking"]') !== null).toBe(want.thinking);
    expect(screen.getByRole("button", { name: want.submit })).toBeInTheDocument();
    expect(screen.getByRole("textbox", { name: "Message" })).toBeInTheDocument();
  });

  it("shows the empty title and sentence without a scroller", () => {
    const { container } = render(<ChatView data={fixture("empty")} />);
    expect(screen.getByRole("heading", { name: "Start a conversation" })).toBeInTheDocument();
    expect(screen.getByText("Ask about your code, tests or deployments.")).toBeInTheDocument();
    expect(container.querySelector('[data-slot="message-scroller"]')).toBeNull();
  });

  it("shimmers Thinking inside a reply that has no content yet", () => {
    const { container } = render(<ChatView data={fixture("streaming")} />);
    const reply = row(container, "m2");
    const line = reply.querySelector('[data-slot="trace-line"]');
    expect(line).toHaveTextContent("Thinking");
    expect(line).toHaveAttribute("data-status", "running");
    expect(reply.querySelector('[data-slot="message"]')).toHaveAttribute("aria-busy", "true");
  });

  it("draws the user's bubble at the end and the reply as ghost markdown", () => {
    const { container } = render(<ChatView data={fixture("conversation")} />);
    const user = row(container, "m1").querySelector('[data-slot="bubble"]');
    expect(user).toHaveAttribute("data-variant", "muted");
    expect(user).toHaveAttribute("data-align", "end");

    const reply = row(container, "m2");
    const bubble = reply.querySelector('[data-slot="bubble"]');
    expect(bubble).toHaveAttribute("data-variant", "ghost");
    expect(bubble).toHaveAttribute("data-align", "start");
    expect(bubble).toHaveTextContent("inner join");
    expect(bubble).not.toHaveTextContent("**");

    const traces = all(reply, '[data-slot="trace"]');
    expect(traces).toHaveLength(1);
    expect(
      all(traces[0]!, '[data-slot="trace-line"]').map((el) => el.textContent),
    ).toEqual(["Ran read_file", "Thought for 4s"]);
  });

  it("emits footer actions with the originating message id", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    const { container } = render(<ChatView data={fixture("conversation")} onEvent={onEvent} />);
    const question = within(row(container, "m1"));
    const reply = within(row(container, "m2"));

    expect(reply.getByRole("button", { name: "Good response" })).toHaveAttribute(
      "aria-pressed",
      "true",
    );
    await user.click(question.getByRole("button", { name: "Edit" }));
    await user.click(reply.getByRole("button", { name: "Copy" }));
    await user.click(reply.getByRole("button", { name: "Retry response" }));
    await user.click(reply.getByRole("button", { name: "Bad response" }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.message.edit", payload: { messageId: "m1" } }],
      [{ action: "aiux.message.copy", payload: { messageId: "m2" } }],
      [{ action: "aiux.message.retry", payload: { messageId: "m2" } }],
      [{ action: "aiux.message.feedback", payload: { messageId: "m2", value: "bad" } }],
    ]);
    await expect(navigator.clipboard.readText()).resolves.toContain("**inner join**");
  });

  it("shows the failure and retries it by message id", () => {
    const onEvent = vi.fn();
    render(<ChatView data={fixture("error")} onEvent={onEvent} />);
    expect(screen.getByRole("alert")).toHaveTextContent("The model request failed.");
    fireEvent.click(screen.getByRole("button", { name: "Retry" }));
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.error.retry", payload: { messageId: "m2" } }],
    ]);
    expect(screen.getByRole("textbox", { name: "Message" })).toHaveValue(
      "Summarise the open pull requests for the payments team.",
    );
  });

  it("keeps non-Latin text and the footer", () => {
    const { container } = render(<ChatView data={fixture("unicode")} />);
    expect(row(container, "m1")).toHaveTextContent("请用中文回复。");
    expect(row(container, "m2")).toHaveTextContent("14:32");
    expect(screen.getByPlaceholderText("Envoyer un message")).toBeInTheDocument();
  });
});

describe("ChatView composition", () => {
  const parts: ChatPartData[] = [
    { type: "tool", id: "t", name: "grep", state: "input-available" },
    { type: "mystery", id: "u" } as unknown as ChatPartData,
    { type: "reasoning", id: "r", text: "Because.", streaming: false },
    { type: "checkpoint", id: "c", label: "Saved" },
    { type: "task", id: "k", title: "Check files", status: "complete", items: [] },
    {
      type: "sources",
      id: "s",
      sources: [{ id: "doc", url: "https://example.com/a", title: "Docs" }],
    },
    {
      type: "suggestion",
      id: "g",
      suggestions: [{ id: "g1", label: "Run tests", prompt: "Run the tests" }],
    },
    { type: "text", id: "x", text: "See [the docs](aiux-cite:doc)." },
  ];
  const data: ChatData = {
    messages: [{ id: "a", role: "assistant", parts }],
  };

  it("groups neighbouring trace parts and skips unknown and suggestion parts", () => {
    expect(
      groupChatParts(parts).map((group) =>
        group.kind === "trace" ? group.parts.map((p) => p.type) : group.part.type,
      ),
    ).toEqual([["tool", "reasoning"], "checkpoint", ["task", "sources"], "text"]);
  });

  it("puts the latest suggestions above the input and emits them", () => {
    const onEvent = vi.fn();
    const { container } = render(<ChatView data={data} onEvent={onEvent} />);
    const footer = container.querySelector<HTMLElement>('[data-slot="chat-footer"]')!;
    fireEvent.click(within(footer).getByRole("button", { name: "Run tests" }));
    expect(screen.getAllByRole("button", { name: "Run tests" })).toHaveLength(1);
    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.suggestion.select",
          payload: { suggestionId: "g1", prompt: "Run the tests", messageId: "a", partId: "g" },
        },
      ],
    ]);
  });

  it("drops suggestions once a newer message arrives", () => {
    const next: ChatData = {
      messages: [...data.messages, { id: "b", role: "user", text: "Thanks" }],
    };
    expect(getChatPresentation(next).suggestions).toEqual([]);
  });

  it("resolves citations from the message's sources", () => {
    render(<ChatView data={data} />);
    expect(screen.getByRole("button", { name: /Source:.*the docs/ })).toBeInTheDocument();
  });

  it("adds plain text after parts that have none", () => {
    const message = { id: "m", role: "assistant" as const, text: "Done", parts: [parts[0]!] };
    expect(getChatMessageParts(message).map((p) => p.type)).toEqual(["tool", "text"]);
    expect(
      getChatMessageParts({ ...message, parts: [parts.at(-1)!] }).map((p) => p.id),
    ).toEqual(["x"]);
  });

  it("gives Thinking its own row before the reply exists", () => {
    const { container } = render(
      <ChatView data={{ status: "submitted", messages: [{ id: "q", role: "user", text: "Hi" }] }} />,
    );
    expect(rows(container)).toHaveLength(2);
    expect(rows(container)[1]!.querySelector('[data-slot="chat-thinking"]')).not.toBeNull();
    expect(screen.getByRole("button", { name: "Sending" })).toBeDisabled();
  });

  it("leaves no row for a settled reply with nothing in it", () => {
    const { container } = render(
      <ChatView data={{ status: "ready", messages: [{ id: "a", role: "assistant", parts: [] }] }} />,
    );
    expect(rows(container)).toHaveLength(0);
  });

  it("keeps the reader's toggle when parts arrive", () => {
    const first: ChatData = {
      status: "streaming",
      messages: [{ id: "a", role: "assistant", streaming: true, parts: [parts[2]!] }],
    };
    const { rerender } = render(<ChatView data={first} />);
    const trigger = () => screen.getByRole("button", { name: "Thought" });
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
    fireEvent.click(trigger());
    rerender(
      <ChatView
        data={{
          ...first,
          messages: [{ ...first.messages[0]!, parts: [parts[2]!, parts[0]!, parts.at(-1)!] }],
        }}
      />,
    );
    expect(trigger()).toHaveAttribute("aria-expanded", "true");
  });

  it("sends from the composer and cancels while streaming", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    const { rerender } = render(<ChatView data={{ messages: [] }} onEvent={onEvent} />);
    await user.type(screen.getByRole("textbox", { name: "Message" }), "Hi{Enter}");
    expect(onEvent).toHaveBeenLastCalledWith({
      action: "aiux.composer.send",
      payload: { text: "Hi", attachmentIds: [] },
    });
    rerender(<ChatView data={{ messages: [], status: "streaming" }} onEvent={onEvent} />);
    await user.click(screen.getByRole("button", { name: "Stop" }));
    expect(onEvent).toHaveBeenLastCalledWith({ action: "aiux.composer.cancel", payload: {} });
  });
});
