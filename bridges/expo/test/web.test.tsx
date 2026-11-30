import { createElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it, vi } from "vitest";

import { AIReasoning, AITerminal } from "../src/elements/index.web";
import { resolveWebTheme } from "../src/elements/webTheme";

vi.mock("react-native", () => ({
  useColorScheme: () => "light",
  View: ({ children }: { children?: ReactNode }) =>
    createElement("section", null, children),
}));

describe("web element wrappers", () => {
  it("render the aiux-web data view inside a View", () => {
    const markup = renderToStaticMarkup(
      <AITerminal data={{ command: "pnpm test", output: "", status: "running" }} />,
    );
    expect(markup).toMatch(/^<section><div/);
    expect(markup).toContain("pnpm test");
    expect(AIReasoning.displayName).toBe("AIReasoning");
  });

  it("force the scheme with a class and variables", () => {
    const markup = renderToStaticMarkup(
      <AIReasoning
        data={{ text: "", streaming: true }}
        theme={{ colorScheme: "dark", colors: { accent: "#123456" } }}
      />,
    );
    expect(markup).toContain('class="aie dark"');
    expect(markup).toContain("--primary:#123456");
  });
});

describe("resolveWebTheme", () => {
  it("leaves the system scheme to the stylesheet", () => {
    expect(resolveWebTheme(undefined, true)).toEqual({
      className: undefined,
      vars: {},
    });
    expect(resolveWebTheme("not json", false).vars).toEqual({});
  });

  it("sets light tokens when light is forced, then host colours", () => {
    const { className, vars } = resolveWebTheme(
      { colorScheme: "light", colors: { background: "#fafafa" } },
      true,
    );
    expect(className).toBe("light");
    expect(vars["--background"]).toBe("#fafafa");
    expect(vars["--foreground"]).toBeDefined();
  });

  it("sets dark tokens when dark is forced, over any host variables", () => {
    const { className, vars } = resolveWebTheme(
      { colorScheme: "dark", colors: { accent: "#123456" } },
      false,
    );
    expect(className).toBe("dark");
    expect(vars["--primary"]).toBe("#123456");
    expect(vars["--background"]).toBe("oklch(0.145 0 0)");
  });

  it("picks the scoped palette for the active scheme", () => {
    const theme = JSON.stringify({
      colors: {
        light: { muted: "#111111" },
        dark: { muted: "#222222", mutedForeground: "#333333" },
      },
    });
    expect(resolveWebTheme(theme, false).vars["--muted-foreground"]).toBe("#111111");
    expect(resolveWebTheme(theme, true).vars["--muted-foreground"]).toBe("#333333");
  });
});
