import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import { AIConversation, type AiuxMessageActions } from "../src/index.js";
import type { AiuxAction, AiuxSnapshot, Message } from "../src/types.js";
import { stubSession } from "./helpers.jsx";

const message = (id: string, role: Message["role"], text: string | null = "Words", status: Message["status"] = "complete"): Message => ({
  id,
  role,
  status,
  parts: text === null ? [] : [{ id: `${id}-p`, type: "text", text }],
}) as Message;

const snapshot = (messages: Message[]): AiuxSnapshot => ({
  protocolVersion: "0.1",
  sessionId: "s",
  messages,
  tools: [],
  approvals: [],
  artifacts: [],
  surfaces: [],
  context: [],
  runs: [],
});

const offer: AiuxMessageActions = {
  assistant: ["copy", "good", "bad"],
  latestAssistant: ["copy", "retry", "good", "bad"],
  latestUser: ["edit"],
  feedback: { a1: "good" },
};

const offered = (id: string): string[] => {
  const article = document.querySelector(`[data-aiux-message="${id}"]`) as HTMLElement;
  return within(article).queryAllByRole("button").map((button) => button.getAttribute("aria-label") ?? button.textContent ?? "");
};

describe("actions a host offers under messages", () => {
  it("offers none unless asked", () => {
    render(<AIConversation session={stubSession(snapshot([message("a1", "assistant")]))} />);
    expect(offered("a1")).toEqual([]);
  });

  it("gives the latest messages their own actions, and none to a reply still arriving", () => {
    render(<AIConversation messageActions={offer} session={stubSession(snapshot([
      message("u1", "user"), message("a1", "assistant"), message("u2", "user"),
      message("a2", "assistant"), message("a3", "assistant", "Half", "streaming"),
    ]))} />);
    expect(offered("u1")).toEqual([]);
    expect(offered("u2")).toEqual(["Edit"]);
    expect(offered("a1")).toEqual(["Copy", "Good response", "Bad response"]);
    // An earlier reply never becomes "latest" because a later one cannot be acted on.
    expect(offered("a2")).toEqual(["Copy", "Good response", "Bad response"]);
    expect(offered("a3")).toEqual([]);
  });

  it("reports a press with the message it was under, and marks what was already thought", async () => {
    const actions: AiuxAction[] = [];
    render(<AIConversation messageActions={offer} onAction={(action) => actions.push(action)}
      session={stubSession(snapshot([message("a1", "assistant")]))} />);
    expect(screen.getByRole("button", { name: "Good response" })).toHaveAttribute("aria-pressed", "true");
    await userEvent.click(screen.getByRole("button", { name: "Retry response" }));
    expect(actions).toEqual([{ id: "aiux.message.retry", payload: { messageId: "a1" } }]);
  });
});
