import { render } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { AIConversation } from "../src/AIConversation.jsx";
import type { AiuxSnapshot, Message } from "../src/types.js";
import { stubSession } from "./helpers.jsx";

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

const words = { id: "a1", role: "assistant", status: "complete", parts: [{ type: "text", id: "p", text: "Words" }] } as Message;

const rootOf = (container: HTMLElement) => container.querySelector(".aiux") as HTMLElement;

describe("edges a host covers with its own chrome", () => {
  it("changes nothing when the host covers none", () => {
    const { container } = render(<AIConversation session={stubSession(snapshot([words]))} />);
    const root = rootOf(container);
    expect(root).not.toHaveAttribute("data-aiux-inset-top");
    expect(root).not.toHaveAttribute("data-aiux-inset-bottom");
    expect(root.style.getPropertyValue("--aiux-inset-top")).toBe("");
  });

  it("hands the covered distances to the styles", () => {
    const { container } = render(<AIConversation session={stubSession(snapshot([words]))} topInset={96} bottomInset={72} />);
    const root = rootOf(container);
    expect(root).toHaveAttribute("data-aiux-inset-top");
    expect(root).toHaveAttribute("data-aiux-inset-bottom");
    expect(root.style.getPropertyValue("--aiux-inset-top")).toBe("96px");
    expect(root.style.getPropertyValue("--aiux-inset-bottom")).toBe("72px");
  });

  it("covers the empty conversation too, and treats a non-distance as none", () => {
    const { container } = render(<AIConversation session={stubSession(snapshot([]))} topInset={Number.NaN} bottomInset={-8} />);
    const root = rootOf(container);
    expect(root.style.getPropertyValue("--aiux-inset-top")).toBe("0px");
    expect(root.style.getPropertyValue("--aiux-inset-bottom")).toBe("0px");
  });
});
