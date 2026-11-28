import type { TerminalData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getTerminalPresentation,
  TerminalView,
  type TerminalPresentation,
} from "../../src/elements/terminal.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<TerminalData>("terminal");

function fixture(name: string): TerminalData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No terminal fixture "${name}"`);
  return found.data;
}

const expected: Record<string, TerminalPresentation & { open: boolean }> = {
  running: { title: "Running npm run build", status: "running", open: true },
  done: { title: "Ran git status --short", open: true },
  failed: { title: "pnpm test exited with code 1", status: "error", open: true },
  "unicode output": { title: "Ran command", open: true },
};

const line = (container: HTMLElement) => container.querySelector('[data-slot="trace-line"]');

describe("getTerminalPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { open: _, ...presentation } = expected[name]!;
    expect(getTerminalPresentation(data)).toEqual(presentation);
  });

  it("treats a failed command without an exit code as failed", () => {
    expect(getTerminalPresentation({ command: "make", output: "", status: "error" })).toEqual({
      title: "make failed",
      status: "error",
    });
  });

  it("treats a zero exit code after an error status as failed, not as a code", () => {
    expect(
      getTerminalPresentation({ command: "make", output: "", status: "error", exitCode: 0 }),
    ).toEqual({ title: "make failed", status: "error" });
  });
});

describe("TerminalView", () => {
  it.each(cases)("renders $name open with its output", ({ name, data }) => {
    const { title, status, open } = expected[name]!;
    const { container } = render(<TerminalView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(screen.getByRole("button", { name: title })).toHaveAttribute(
      "aria-expanded",
      String(open),
    );
    expect(line(container)?.getAttribute("data-status") ?? undefined).toBe(status);
    const output = screen.getByLabelText("Output");
    for (const text of data.output.replace(/\u001b\[[0-9;]*m/g, "").split("\n")) {
      const word = text.trim().split(/\s+/)[0];
      if (word) expect(output).toHaveTextContent(word);
    }
  });

  it("stays closed until output first arrives, then opens once", () => {
    const data: TerminalData = { command: "ls", output: "", status: "running" };
    const { rerender } = render(<TerminalView data={data} />);
    const trigger = () => screen.getByRole("button", { name: "Running ls" });
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByLabelText("Output")).not.toBeInTheDocument();

    rerender(<TerminalView data={{ ...data, output: "a.txt\n" }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "true");
  });

  it("keeps the reader's choice when output keeps arriving", async () => {
    const user = userEvent.setup();
    const data: TerminalData = { command: "ls", output: "a\n", status: "running" };
    const { rerender } = render(<TerminalView data={data} />);

    await user.click(screen.getByRole("button", { name: "Running ls" }));
    rerender(<TerminalView data={{ ...data, output: "a\nb\n" }} />);
    expect(screen.getByRole("button", { name: "Running ls" })).toHaveAttribute(
      "aria-expanded",
      "false",
    );
  });

  it("copies the output without ANSI codes", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(<TerminalView data={fixture("done")} />);

    await user.click(screen.getByRole("button", { name: "Copy output" }));
    expect(write).toHaveBeenCalledWith(
      "M  src/app.ts\nM  src/lib/format-date.ts\n?? notes.txt\n",
    );
  });

  it("emits a clear event", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<TerminalView data={fixture("done")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Clear output" }));
    expect(onEvent.mock.calls).toEqual([[{ action: "aiux.terminal.clear", payload: {} }]]);
  });

  it("disables copy when there is no output yet", () => {
    render(<TerminalView data={{ command: "ls", output: "", status: "running" }} />);
    expect(screen.getByRole("button", { name: "Copy output" })).toBeDisabled();
  });

  it("keeps the reader's closed choice across rerenders", async () => {
    const user = userEvent.setup();
    const data = fixture("done");
    const { rerender } = render(<TerminalView data={data} />);
    const trigger = () => screen.getByRole("button", { name: "Ran git status --short" });

    await user.click(trigger());
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
    rerender(<TerminalView data={{ ...data, exitCode: 0 }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
  });
});
