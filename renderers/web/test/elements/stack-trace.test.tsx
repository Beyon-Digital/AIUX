import type { StackTraceData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  formatStackTrace,
  getStackTracePresentation,
  StackTraceView,
} from "../../src/elements/stack-trace.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<StackTraceData>("stack-trace");

function fixture(name: string): StackTraceData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No stack-trace fixture "${name}"`);
  return found.data;
}

const expected: Record<string, { title: string; open: boolean }> = {
  "node error": {
    title: "Failed: TypeError: Cannot read properties of undefined (reading 'id')",
    open: false,
  },
  "timeout without frames": { title: "Failed: Request timed out after 30 seconds", open: false },
  "unicode message": {
    title: "Failed: KeyError: Clé introuvable : données utilisateur 找不到键",
    open: true,
  },
};

describe("getStackTracePresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("titles $name as a failure", ({ name, data }) => {
    expect(getStackTracePresentation(data)).toEqual({
      title: expected[name]!.title,
      status: "error",
    });
  });
});

describe("formatStackTrace", () => {
  it("writes the summary and one line per frame", () => {
    expect(
      formatStackTrace({
        errorType: "Error",
        message: "boom",
        frames: [
          { functionName: "f", file: "a.ts", line: 1, column: 2 },
          { file: "b.ts" },
          { functionName: "g" },
        ],
      }),
    ).toBe("Error: boom\n    at f (a.ts:1:2)\n    at <anonymous> (b.ts)\n    at g");
  });
});

describe("StackTraceView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { container } = render(<StackTraceView data={data} className="custom" />);
    const { title, open } = expected[name]!;

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(screen.getByRole("button", { name: title })).toHaveAttribute(
      "aria-expanded",
      String(open),
    );
    expect(container.querySelector('[data-slot="trace-line"]')).toHaveAttribute(
      "data-status",
      "error",
    );
  });

  it("shows the full message and frames once expanded", async () => {
    const user = userEvent.setup();
    render(<StackTraceView data={fixture("node error")} />);

    await user.click(screen.getByRole("button", { name: /Failed: TypeError/ }));
    expect(screen.getByText("TypeError: Cannot read properties of undefined (reading 'id')")).toBeVisible();
    const frames = screen.getByLabelText("Stack frames");
    expect(frames.querySelectorAll('[data-slot="stack-frame"]')).toHaveLength(3);
  });

  it("dims internal frames", async () => {
    const user = userEvent.setup();
    render(<StackTraceView data={fixture("node error")} />);
    await user.click(screen.getByRole("button", { name: /Failed: TypeError/ }));

    const internal = screen
      .getByRole("button", { name: "node:internal/process/task_queues:95" })
      .closest('[data-slot="stack-frame"]');
    expect(internal).toHaveAttribute("data-internal", "true");
    expect(internal).toHaveClass("opacity-60");
    const app = screen.getByRole("button", { name: "src/orders/service.ts:88:21" }).closest("li");
    expect(app).not.toHaveAttribute("data-internal");
  });

  it("opens the frame file with its position", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<StackTraceView data={fixture("node error")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: /Failed: TypeError/ }));
    await user.click(screen.getByRole("button", { name: "src/orders/service.ts:88:21" }));
    await user.click(screen.getByRole("button", { name: "node:internal/process/task_queues:95" }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.stacktrace.openFrame", payload: { file: "src/orders/service.ts", line: 88, column: 21 } }],
      [{ action: "aiux.stacktrace.openFrame", payload: { file: "node:internal/process/task_queues", line: 95 } }],
    ]);
  });

  it("copies the raw trace when given", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(<StackTraceView data={fixture("node error")} />);

    await user.click(screen.getByRole("button", { name: "Copy stack trace" }));
    expect(write).toHaveBeenLastCalledWith(fixture("node error").raw);
  });

  it("copies the formatted trace when there is no raw text", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(<StackTraceView data={fixture("timeout without frames")} />);

    await user.click(screen.getByRole("button", { name: "Copy stack trace" }));
    expect(write).toHaveBeenLastCalledWith("Request timed out after 30 seconds");
  });

  it("omits the frame list when there are no frames", async () => {
    const user = userEvent.setup();
    render(<StackTraceView data={fixture("timeout without frames")} />);

    await user.click(screen.getByRole("button", { name: /Failed: Request timed out/ }));
    expect(screen.queryByLabelText("Stack frames")).not.toBeInTheDocument();
  });

  it("keeps the reader's choice across rerenders", async () => {
    const user = userEvent.setup();
    const data = fixture("unicode message");
    const { rerender } = render(<StackTraceView data={data} />);
    const trigger = () => screen.getByRole("button", { name: expected["unicode message"]!.title });

    await user.click(trigger());
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
    rerender(<StackTraceView data={{ ...data, defaultOpen: true, raw: "new" }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
  });
});
