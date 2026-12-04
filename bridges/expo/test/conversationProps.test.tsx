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
});
