import type { ReasoningData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  getReasoningPresentation,
  ReasoningView,
  type ReasoningPresentation,
} from "../../src/elements/reasoning.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ReasoningData>("reasoning");

function fixture(name: string): ReasoningData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No reasoning fixture "${name}"`);
  return found.data;
}

/** `open` is undefined when the element is a plain line with no trigger. */
const expected: Record<string, ReasoningPresentation & { open?: boolean }> = {
  "streaming with text": { title: "Thinking", status: "running", open: true },
  done: { title: "Thought for 7s", open: false },
  short: { title: "Thought for 1s", open: false },
  "no text yet": { title: "Thinking", status: "running" },
};

const triggerLine = (container: HTMLElement) =>
  container.querySelector('[data-slot="trace-line"]');

describe("getReasoningPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { open: _open, ...presentation } = expected[name]!;
    expect(getReasoningPresentation(data)).toEqual(presentation);
  });

  it("says Thought without a duration", () => {
    expect(getReasoningPresentation({ streaming: false })).toEqual({ title: "Thought" });
  });

  it("rounds to whole seconds with a minimum of one", () => {
    expect(getReasoningPresentation({ streaming: false, durationMs: 0 })).toEqual({
      title: "Thought for 1s",
    });
    expect(getReasoningPresentation({ streaming: false, durationMs: 59_600 })).toEqual({
      title: "Thought for 60s",
    });
  });
});

describe("ReasoningView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, status, open } = expected[name]!;
    const { container } = render(<ReasoningView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(triggerLine(container)?.getAttribute("data-status") ?? undefined).toBe(status);

    if (open === undefined) {
      expect(screen.queryByRole("button")).not.toBeInTheDocument();
      expect(screen.getByText(title)).toBeInTheDocument();
      return;
    }

    const trigger = screen.getByRole("button", { name: title });
    expect(trigger).toHaveAttribute("aria-expanded", String(open));
  });

  it("shows the thought text once expanded", async () => {
    const user = userEvent.setup();
    render(<ReasoningView data={fixture("done")} />);

    expect(screen.queryByText(/The expiry check compares against/)).not.toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Thought for 7s" }));
    expect(screen.getByText(/The expiry check compares against/)).toBeVisible();
  });

  it("follows defaultOpen when set", () => {
    render(<ReasoningView data={{ ...fixture("done"), defaultOpen: true }} />);
    expect(screen.getByRole("button", { name: "Thought for 7s" })).toHaveAttribute(
      "aria-expanded",
      "true",
    );
  });

  it("renders nothing when there is no text and no stream", () => {
    const { container } = render(<ReasoningView data={{ text: "", streaming: false }} />);
    expect(container).toBeEmptyDOMElement();
  });

  it("closes once streaming ends, unless the reader chose", async () => {
    const user = userEvent.setup();
    const streaming = fixture("streaming with text");
    const { rerender } = render(<ReasoningView data={streaming} />);
    expect(screen.getByRole("button", { name: "Thinking" })).toHaveAttribute(
      "aria-expanded",
      "true",
    );

    rerender(<ReasoningView data={{ ...streaming, streaming: false, durationMs: 3000 }} />);
    expect(screen.getByRole("button", { name: "Thought for 3s" })).toHaveAttribute(
      "aria-expanded",
      "false",
    );
  });

  it("keeps the reader's toggle through rerenders", async () => {
    const user = userEvent.setup();
    const streaming = fixture("streaming with text");
    const { rerender } = render(<ReasoningView data={streaming} />);

    await user.click(screen.getByRole("button", { name: "Thinking" }));
    rerender(
      <ReasoningView
        data={{ ...streaming, streaming: false, text: `${streaming.text} More.`, durationMs: 4000 }}
      />,
    );
    expect(screen.getByRole("button", { name: "Thought for 4s" })).toHaveAttribute(
      "aria-expanded",
      "false",
    );
  });
});
