import type { ToolData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getToolPresentation,
  Tool,
  ToolContent,
  ToolHeader,
  ToolView,
  type ToolPresentation,
} from "../../src/elements/index.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ToolData>("tool");

function fixture(name: string): ToolData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No tool fixture "${name}"`);
  return found.data;
}

const expected: Record<string, ToolPresentation & { collapsible?: true }> = {
  "input streaming": { title: "Running search_files", status: "running" },
  "input available": { title: "Running run_tests", status: "running" },
  "approval requested": { title: "Delete dist/old.js?" },
  "approval responded": { title: "Running run_shell", status: "running" },
  "output available": { title: "Ran read_file", collapsible: true },
  "output error": { title: "Failed to run fetch_url", status: "error", collapsible: true },
  "output denied": { title: "Denied push_branch" },
};

const line = (container: HTMLElement) =>
  container.querySelector('[data-slot="trace-line"]');

describe("getToolPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { collapsible: _, ...presentation } = expected[name]!;
    expect(getToolPresentation(data)).toEqual(presentation);
  });

  it.each(["input streaming", "input available"])(
    "fails %s once the chat stops streaming",
    (name) => {
      const data = fixture(name);
      expect(getToolPresentation({ ...data, streaming: false })).toEqual({
        title: `Failed to run ${data.name}`,
        status: "error",
      });
    },
  );

  it("treats a missing streaming flag as still running", () => {
    expect(
      getToolPresentation({ id: "a", name: "x", state: "input-available" }),
    ).toEqual({ title: "Running x", status: "running" });
  });

  it("lets title override the derived one", () => {
    expect(
      getToolPresentation({ ...fixture("output available"), title: "Read config" }),
    ).toEqual({ title: "Read config" });
  });

  it("falls back to a question when the approval has no title", () => {
    expect(
      getToolPresentation({ id: "a", name: "x", state: "approval-requested" }),
    ).toEqual({ title: "Run x?" });
  });
});

describe("ToolView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, status, collapsible } = expected[name]!;
    const { container } = render(<ToolView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(screen.getByText(title)).toBeInTheDocument();
    if (data.state === "approval-requested") {
      expect(screen.getByRole("button", { name: "Deny" })).toBeEnabled();
      expect(screen.getByRole("button", { name: "Approve" })).toBeEnabled();
      expect(screen.getByText("This cannot be undone.")).toBeInTheDocument();
      return;
    }

    // Raw input and output stay hidden until the reader expands.
    expect(container.querySelector('[data-slot="code-block"]')).toBeNull();
    expect(line(container)?.getAttribute("data-status") ?? undefined).toBe(status);
    if (collapsible) {
      expect(screen.getByRole("button", { name: title })).toHaveAttribute(
        "aria-expanded",
        "false",
      );
    } else {
      expect(screen.queryByRole("button")).not.toBeInTheDocument();
    }
  });

  it("shows input and output after expanding", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(<ToolView data={fixture("output available")} />);

    await user.click(screen.getByRole("button", { name: "Ran read_file" }));
    expect(screen.getByLabelText("Input")).toHaveTextContent("src/config.ts");
    expect(screen.getByLabelText("Output")).toHaveTextContent('"lines": 42');

    await user.click(screen.getByRole("button", { name: "Copy input" }));
    expect(write).toHaveBeenCalledWith(
      JSON.stringify({ path: "src/config.ts" }, null, 2),
    );
  });

  it("shows the error text in a destructive block", async () => {
    const user = userEvent.setup();
    render(<ToolView data={fixture("output error")} />);

    await user.click(screen.getByRole("button", { name: "Failed to run fetch_url" }));
    const error = screen.getByLabelText("Error");
    expect(error).toHaveTextContent("HTTP 503 from the status page. Try again later.");
    expect(error.closest('[data-slot="code-block"]')).toHaveAttribute(
      "data-variant",
      "destructive",
    );
    expect(screen.queryByLabelText("Output")).not.toBeInTheDocument();
  });

  it("follows defaultOpen until the reader chooses", async () => {
    const user = userEvent.setup();
    const data = fixture("output available");
    const { rerender } = render(<ToolView data={data} />);
    const trigger = () => screen.getByRole("button", { name: "Ran read_file" });

    rerender(<ToolView data={{ ...data, defaultOpen: true }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "true");

    await user.click(trigger());
    rerender(<ToolView data={{ ...data, defaultOpen: true, output: "new" }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "false");

    // Another call starts from its own automatic state.
    rerender(<ToolView data={{ ...data, id: "other", defaultOpen: true }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "true");
  });

  it("becomes collapsible when the output arrives", () => {
    const data: ToolData = { id: "a", name: "x", state: "input-available" };
    const { rerender } = render(<ToolView data={data} />);
    expect(screen.queryByRole("button")).not.toBeInTheDocument();

    rerender(<ToolView data={{ ...data, state: "output-available", output: 0 }} />);
    expect(screen.getByRole("button", { name: "Ran x" })).toBeInTheDocument();
  });

  it.each([
    ["Approve", "approved"],
    ["Deny", "rejected"],
  ])("resolves the approval on %s, once", async (label, decision) => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<ToolView data={fixture("approval requested")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: label }));
    expect(screen.getByRole("button", { name: "Approve" })).toBeDisabled();
    expect(screen.getByRole("button", { name: "Deny" })).toBeDisabled();
    await user.click(screen.getByRole("button", { name: label }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.approval.resolve", payload: { approvalId: "ap-201", decision } }],
    ]);
  });

  it("names the tool and shows its input above Deny and Approve", () => {
    const data = fixture("approval requested");
    render(<ToolView data={data} />);

    const named = screen.getByText(`Tool: ${data.name}`);
    const input = screen.getByLabelText("Input");
    expect(input).toHaveTextContent("dist/old.js");
    expect(input).toHaveAttribute("data-wrap", "true");
    expect(input).toHaveClass("max-h-64");
    for (const name of ["Deny", "Approve"]) {
      const button = screen.getByRole("button", { name });
      for (const above of [named, input]) {
        expect(above.compareDocumentPosition(button)).toBe(Node.DOCUMENT_POSITION_FOLLOWING);
      }
    }
  });

  it("names the tool when there is no input", () => {
    render(<ToolView data={{ id: "a", name: "wipe", state: "approval-requested" }} />);
    expect(screen.getByText("Tool: wipe")).toBeInTheDocument();
    expect(screen.queryByLabelText("Input")).not.toBeInTheDocument();
  });

  it("enables the buttons again for a new approval", async () => {
    const user = userEvent.setup();
    const data = fixture("approval requested");
    const { rerender } = render(<ToolView data={data} />);
    await user.click(screen.getByRole("button", { name: "Approve" }));

    rerender(<ToolView data={{ ...data, approval: { id: "ap-999" } }} />);
    expect(screen.getByRole("button", { name: "Approve" })).toBeEnabled();
  });
});

describe("Tool composables", () => {
  it("composes custom content", async () => {
    const user = userEvent.setup();
    render(
      <Tool>
        <ToolHeader title="Custom call" />
        <ToolContent>Custom detail</ToolContent>
      </Tool>,
    );
    await user.click(screen.getByRole("button", { name: "Custom call" }));
    expect(screen.getByText("Custom detail")).toBeVisible();
  });
});
