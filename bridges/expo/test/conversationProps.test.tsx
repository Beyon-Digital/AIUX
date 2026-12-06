import { createElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";

import { AIConversation } from "../src/AIConversation";

const seen: Record<string, unknown>[] = [];

vi.mock("react-native", () => ({
  View: ({ children }: { children?: ReactNode }) =>
    createElement("section", null, children),
}));
vi.mock("../src/AIUXNative", () => ({
  getNativeModule: () => null,
  getNativeView: () => (props: Record<string, unknown>) => {
    seen.push(props);
    return null;
  },
}));
vi.mock("../src/sessions", () => ({ createAIUXSession: async () => {} }));

describe("native conversation props", () => {
  it("hands the host's composer settings to the native view", () => {
    renderToStaticMarkup(
      <AIConversation
        sessionId="s"
        composerPlaceholder="Ask anything"
        defaultDraft="Half a"
        composerStyle="solid"
        showHeader={false}
      />,
    );
    expect(seen.at(-1)).toMatchObject({
      composerPlaceholder: "Ask anything",
      defaultDraft: "Half a",
      composerStyle: "solid",
      showHeader: false,
    });
  });

  it("keeps the platform defaults when the host says nothing", () => {
    renderToStaticMarkup(<AIConversation sessionId="s" />);
    expect(seen.at(-1)).toMatchObject({ showHeader: true, composerStyle: "automatic" });
    expect(seen.at(-1)?.composerPlaceholder).toBeUndefined();
    expect(seen.at(-1)?.defaultDraft).toBeUndefined();
  });

  it("hands the edges the host covers to the native view", () => {
    renderToStaticMarkup(<AIConversation sessionId="s" topInset={96} bottomInset={0} />);
    expect(seen.at(-1)).toMatchObject({ topInset: 96, bottomInset: 0 });
  });

  it("leaves both edges to the platform when the host covers neither", () => {
    renderToStaticMarkup(<AIConversation sessionId="s" />);
    expect(seen.at(-1)?.topInset).toBeUndefined();
    expect(seen.at(-1)?.bottomInset).toBeUndefined();
  });

  it("hands the offered message actions across as JSON", () => {
    renderToStaticMarkup(
      <AIConversation sessionId="s" messageActions={{ latestUser: ["edit"], feedback: { m1: "bad" } }} />,
    );
    expect(JSON.parse(seen.at(-1)?.messageActions as string)).toEqual({ latestUser: ["edit"], feedback: { m1: "bad" } });
  });
});
