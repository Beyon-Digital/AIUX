import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
} from "../src/components/ui/trace.js";

// Collapsible motion (design/elements/SPEC.md). jsdom does not run CSS animations, so the
// animation itself is checked through the stylesheet and the attributes that select it.

const here = dirname(fileURLToPath(import.meta.url));
const builtCss = readFileSync(join(here, "../dist/styles.css"), "utf8");
const sourceCss = readFileSync(join(here, "../src/styles/elements.css"), "utf8");

function Harness({
  defaultOpen,
  keepMounted,
}: {
  defaultOpen?: boolean | undefined;
  keepMounted?: boolean | undefined;
}) {
  return (
    <TraceCollapsible defaultOpen={defaultOpen}>
      <TraceCollapsibleTrigger>Steps</TraceCollapsibleTrigger>
      <TraceCollapsibleContent keepMounted={Boolean(keepMounted)}>
        <button type="button">Inner</button>
      </TraceCollapsibleContent>
    </TraceCollapsible>
  );
}

const content = (container: HTMLElement) =>
  container.querySelector<HTMLElement>("[data-collapsible-content]");

describe("collapsible motion: stylesheet", () => {
  it("defines the height and fade keyframes in the built CSS", () => {
    expect(builtCss).toContain("@keyframes aie-collapse-down");
    expect(builtCss).toContain("@keyframes aie-collapse-up");
    expect(builtCss).toContain("--radix-collapsible-content-height");
    expect(builtCss).toContain("--aie-collapse-open");
    expect(builtCss).toContain("--aie-collapse-close");
  });

  it("turns animations off under prefers-reduced-motion", () => {
    const block = sourceCss.slice(sourceCss.indexOf("@media (prefers-reduced-motion: reduce) {\n  [data-collapsible-content]"));
    expect(block).toMatch(/\[data-collapsible-content\] \{\s*animation: none !important;/);
  });

  it("keeps closed content clipped and hidden", () => {
    expect(sourceCss).toMatch(/\[data-collapsible-content\]\[data-state="closed"\] \{[^}]*visibility: hidden/);
    expect(sourceCss).toMatch(/\[data-collapsible-content\]\[data-motion\] \{\s*overflow: hidden;/);
  });
});

describe("collapsible motion: attributes", () => {
  it("content open on first render has no motion marker", () => {
    const { container } = render(<Harness defaultOpen />);
    const el = content(container);
    expect(el?.getAttribute("data-state")).toBe("open");
    expect(el?.hasAttribute("data-motion")).toBe(false);
  });

  it("the first close arms motion and the content stays mounted for the exit", async () => {
    const user = userEvent.setup();
    const { container } = render(<Harness defaultOpen keepMounted />);
    await user.click(screen.getByRole("button", { name: /Steps/ }));
    const el = content(container);
    expect(el?.getAttribute("data-state")).toBe("closed");
    expect(el?.hasAttribute("data-motion")).toBe(true);
  });

  it("keepMounted closed content is inert, so it is not focusable or read", async () => {
    const user = userEvent.setup();
    const { container } = render(<Harness keepMounted />);
    const el = content(container);
    expect(el?.getAttribute("data-state")).toBe("closed");
    expect(el?.hasAttribute("inert")).toBe(true);
    await user.click(screen.getByRole("button", { name: /Steps/ }));
    expect(content(container)?.hasAttribute("inert")).toBe(false);
    expect(content(container)?.getAttribute("data-state")).toBe("open");
  });

  it("opening from closed arms motion", async () => {
    const user = userEvent.setup();
    const { container } = render(<Harness />);
    expect(screen.queryByRole("button", { name: "Inner" })).toBeNull();
    await user.click(screen.getByRole("button", { name: /Steps/ }));
    const el = content(container);
    expect(el?.getAttribute("data-state")).toBe("open");
    expect(el?.hasAttribute("data-motion")).toBe(true);
  });

  it("automatic open and close arm motion the same way", () => {
    function Controlled({ open }: { open: boolean }) {
      return (
        <TraceCollapsible open={open} onOpenChange={() => {}}>
          <TraceCollapsibleTrigger>Reasoning</TraceCollapsibleTrigger>
          <TraceCollapsibleContent keepMounted>
            <p>Thinking</p>
          </TraceCollapsibleContent>
        </TraceCollapsible>
      );
    }
    const { container, rerender } = render(<Controlled open />);
    expect(content(container)?.hasAttribute("data-motion")).toBe(false);
    rerender(<Controlled open={false} />);
    expect(content(container)?.getAttribute("data-state")).toBe("closed");
    expect(content(container)?.hasAttribute("data-motion")).toBe(true);
  });

  it("growing content while open does not arm or restart motion", () => {
    function Growing({ lines }: { lines: number }) {
      return (
        <TraceCollapsible defaultOpen>
          <TraceCollapsibleTrigger>Output</TraceCollapsibleTrigger>
          <TraceCollapsibleContent>
            {Array.from({ length: lines }, (_, i) => (
              <p key={i}>line {i}</p>
            ))}
          </TraceCollapsibleContent>
        </TraceCollapsible>
      );
    }
    const { container, rerender } = render(<Growing lines={1} />);
    rerender(<Growing lines={5} />);
    expect(content(container)?.getAttribute("data-state")).toBe("open");
    expect(content(container)?.hasAttribute("data-motion")).toBe(false);
  });
});

describe("collapsible motion: chevron", () => {
  it("rotates with the collapse durations and easing", () => {
    const { container } = render(<Harness />);
    const icon = container.querySelector<HTMLElement>('[data-slot="trace-icon"]');
    const cls = icon?.getAttribute("class") ?? "";
    expect(cls).toContain("duration-(--aie-collapse-close)");
    expect(cls).toContain("ease-(--aie-collapse-easing)");
    expect(cls).toContain("group-aria-expanded/trace-collapsible-trigger:duration-(--aie-collapse-open)");
    expect(cls).toContain("group-aria-expanded/trace-collapsible-trigger:rotate-90");
  });
});
