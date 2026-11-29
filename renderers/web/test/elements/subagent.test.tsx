import type { SubagentData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getSubagentPresentation,
  SubagentView,
  type SubagentPresentation,
} from "../../src/elements/subagent.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<SubagentData>("subagent");

function fixture(name: string): SubagentData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No subagent fixture "${name}"`);
  return found.data;
}

const expected: Record<string, SubagentPresentation & { calls: (string | undefined)[] }> = {
  running: {
    title: "Running the researcher agent",
    status: "running",
    calls: [undefined, "running"],
  },
  complete: {
    title: "Ran the reviewer agent",
    description: "1m 5s",
    calls: [undefined, undefined],
  },
  failed: {
    title: "Failed to run the migrator agent",
    status: "error",
    description: "5s",
    calls: ["error"],
  },
};

/** The trigger's name starts with the title; badges and duration follow it. */
const trigger = (title: string) =>
  screen.getByRole("button", { name: (name: string) => name.startsWith(title) });

describe("getSubagentPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { calls: _, ...presentation } = expected[name]!;
    expect(getSubagentPresentation(data)).toEqual(presentation);
  });

  it("reads an unknown status as pending", () => {
    const data = { ...fixture("running"), status: "mystery" as SubagentData["status"] };
    expect(getSubagentPresentation(data)).toEqual({
      title: "Running the researcher agent",
      status: "pending",
    });
  });
});

describe("SubagentView", () => {
  it.each(cases)("renders $name", async ({ name, data }) => {
    const user = userEvent.setup();
    const { title, status, description, calls } = expected[name]!;
    const { container } = render(<SubagentView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(trigger(title)).toHaveAttribute("aria-expanded", "false");
    if (description) expect(trigger(title)).toHaveTextContent(description);
    expect(
      container.querySelector('[data-slot="trace-line"]')?.getAttribute("data-status") ??
        undefined,
    ).toBe(status);
    expect(screen.queryByText(data.task ?? "")).not.toBeInTheDocument();
    expect(screen.queryByLabelText("Output")).not.toBeInTheDocument();

    await user.click(trigger(title));
    const callLines = container.querySelectorAll('[data-slot="subagent-calls"] [data-slot="trace-line"]');
    expect(Array.from(callLines, (line) => line.getAttribute("data-status") ?? undefined)).toEqual(
      calls,
    );
  });

  it("shows the model, task, tools and calls once expanded", async () => {
    const user = userEvent.setup();
    render(<SubagentView data={fixture("running")} />);

    await user.click(trigger("Running the researcher agent"));
    expect(trigger("Running the researcher agent")).toHaveAttribute("aria-expanded", "true");
    expect(screen.getByText("Fast")).toBeInTheDocument();
    expect(
      screen.getByText("Find every call site of parseConfig and note which ones pass a partial config."),
    ).toBeVisible();
    expect(screen.getByText("grep")).toBeVisible();
    expect(screen.getByText("read_file")).toBeVisible();
    expect(screen.getByText("Read config/loader.ts")).toBeVisible();
    expect(screen.queryByLabelText("Output")).not.toBeInTheDocument();
  });

  it("shows the output in a copyable code block", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(<SubagentView data={fixture("complete")} />);

    await user.click(trigger("Ran the reviewer agent"));
    expect(screen.getByLabelText("Output")).toHaveTextContent("No blocking issues found.");
    expect(screen.getByLabelText("Output").closest('[data-slot="code-block"]')).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Copy output" }));
    expect(write).toHaveBeenCalledWith(fixture("complete").output);
  });

  it("opens by default when defaultOpen is set, and the reader's toggle wins", async () => {
    const user = userEvent.setup();
    const data = fixture("complete");
    const { rerender } = render(<SubagentView data={{ ...data, defaultOpen: true }} />);
    expect(trigger("Ran the reviewer agent")).toHaveAttribute("aria-expanded", "true");

    await user.click(trigger("Ran the reviewer agent"));
    rerender(<SubagentView data={{ ...data, defaultOpen: true, output: "new" }} />);
    expect(trigger("Ran the reviewer agent")).toHaveAttribute("aria-expanded", "false");
  });

  it("shows the failure output as the error state", async () => {
    const user = userEvent.setup();
    render(<SubagentView data={fixture("failed")} />);

    await user.click(trigger("Failed to run the migrator agent"));
    expect(screen.getByLabelText("Output")).toHaveTextContent(
      "Error: lock timeout on table orders after 3000 ms",
    );
  });
});
