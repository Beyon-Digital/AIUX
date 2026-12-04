import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import { AIConversation } from "../src/AIConversation.jsx";
import type { AiuxSnapshot } from "../src/types.js";
import { stubSession } from "./helpers.jsx";

const snapshot = (id: string): AiuxSnapshot => ({
  protocolVersion: "0.1",
  sessionId: id,
  session: { id, title: `Chat ${id}`, createdAt: "2026-01-01T00:00:00Z", context: [] },
  messages: [],
  tools: [],
  approvals: [],
  artifacts: [],
  surfaces: [],
  context: [],
  runs: [],
});

const box = () => screen.getByRole("textbox") as HTMLTextAreaElement;

describe("composer settings a host controls", () => {
  it("shows the host's placeholder", () => {
    render(<AIConversation session={stubSession(snapshot("a"))} composerPlaceholder="Ask anything" />);
    expect(box()).toHaveAttribute("placeholder", "Ask anything");
  });

  it("starts from the host's draft and then leaves the reader's text alone", async () => {
    const session = stubSession(snapshot("a"));
    const view = render(<AIConversation session={session} defaultDraft="Half a" />);
    expect(box().value).toBe("Half a");
    await userEvent.type(box(), " thought");
    // A host that stores drafts passes the newest text back; that must not move the caret or undo typing.
    view.rerender(<AIConversation session={session} defaultDraft="Half a th" />);
    expect(box().value).toBe("Half a thought");
  });

  it("keeps each session's draft to itself", async () => {
    const first = stubSession(snapshot("a"));
    const view = render(<AIConversation session={first} />);
    await userEvent.type(box(), "only for a");
    view.rerender(<AIConversation session={stubSession(snapshot("b"))} />);
    expect(box().value).toBe("");
    view.rerender(<AIConversation session={stubSession(snapshot("c"))} defaultDraft="saved for c" />);
    expect(box().value).toBe("saved for c");
  });

  it("can leave out its title bar", () => {
    const session = stubSession(snapshot("a"));
    const view = render(<AIConversation session={session} />);
    expect(screen.getByRole("heading", { name: "Chat a" })).toBeInTheDocument();
    view.rerender(<AIConversation session={session} showHeader={false} />);
    expect(screen.queryByRole("heading", { name: "Chat a" })).toBeNull();
  });
});
