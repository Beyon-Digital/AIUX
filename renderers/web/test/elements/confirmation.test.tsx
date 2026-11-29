import type { ConfirmationData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  ConfirmationView,
  getConfirmationPresentation,
  type ConfirmationPresentation,
} from "../../src/elements/confirmation.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ConfirmationData>("confirmation");

function fixture(name: string): ConfirmationData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No confirmation fixture "${name}"`);
  return found.data;
}

// `undefined` means the approval is still waiting: Approve and Deny are shown instead.
const expected: Record<string, ConfirmationPresentation | undefined> = {
  "approval requested": undefined,
  "approval responded": {
    title: "Approved: Delete the stale build cache?",
    approved: true,
    status: "running",
  },
  approved: { title: "Approved: Write to the migration file?", approved: true },
  denied: { title: "Denied: Push the branch to origin?", approved: false },
  expired: { title: "Expired: Deploy the web bundle to production?", approved: false },
};

const line = (container: HTMLElement) => container.querySelector('[data-slot="trace-line"]');

describe("getConfirmationPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    expect(getConfirmationPresentation(data)).toEqual(expected[name]);
  });

  it("shows a denied response as denied while it is still responded", () => {
    expect(
      getConfirmationPresentation({ ...fixture("approval responded"), approved: false }),
    ).toEqual({ title: "Denied: Delete the stale build cache?", approved: false });
  });

  it("treats an unknown state as the approval request", () => {
    const data = { ...fixture("approval requested"), state: "future-state" as never };
    expect(getConfirmationPresentation(data)).toBeUndefined();
  });
});

describe("ConfirmationView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const presentation = expected[name];
    const { container } = render(<ConfirmationView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");

    if (presentation === undefined) {
      expect(screen.getByRole("group", { name: data.title })).toBeInTheDocument();
      expect(screen.getByText(data.description!)).toBeInTheDocument();
      expect(screen.getByRole("button", { name: "Approve" })).toBeEnabled();
      expect(screen.getByRole("button", { name: "Deny" })).toBeEnabled();
      return;
    }

    expect(screen.getByText(presentation.title)).toBeInTheDocument();
    expect(line(container)?.getAttribute("data-status") ?? undefined).toBe(presentation.status);
    expect(screen.queryByRole("button")).not.toBeInTheDocument();
    expect(container.querySelector('[data-slot="trace-icon"]')).toHaveAttribute(
      "aria-hidden",
      "true",
    );
  });

  it.each([
    ["Approve", "approved"],
    ["Deny", "rejected"],
  ])("resolves the approval on %s, once", async (label, decision) => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<ConfirmationView data={fixture("approval requested")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: label }));
    expect(screen.getByRole("button", { name: "Approve" })).toBeDisabled();
    expect(screen.getByRole("button", { name: "Deny" })).toBeDisabled();
    await user.click(screen.getByRole("button", { name: label }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.approval.resolve", payload: { approvalId: "ap-101", decision } }],
    ]);
  });

  it("switches from the request to the result once the state changes", () => {
    const data = fixture("approval requested");
    const { rerender, container } = render(<ConfirmationView data={data} />);
    expect(screen.getByRole("button", { name: "Approve" })).toBeInTheDocument();

    rerender(<ConfirmationView data={{ ...data, state: "output-available", approved: true }} />);
    expect(screen.queryByRole("button")).not.toBeInTheDocument();
    expect(screen.getByText("Approved: Run a shell command?")).toBeInTheDocument();
    expect(line(container)).toBeInTheDocument();
  });

  it("shows the tool and its input above the buttons while the approval is requested", () => {
    const { container } = render(
      <ConfirmationView
        data={{
          ...fixture("approval requested"),
          toolName: "fs.delete",
          input: { path: "/tmp/cache" },
        }}
      />,
    );

    expect(screen.getByText("Tool: fs.delete")).toBeInTheDocument();
    const input = screen.getByText("Input").closest<HTMLElement>('[data-slot="code-block"]')!;
    expect(input).toHaveTextContent('"path": "/tmp/cache"');
    expect(input.compareDocumentPosition(screen.getByRole("button", { name: "Approve" }))).toBe(
      Node.DOCUMENT_POSITION_FOLLOWING,
    );
    expect(container.querySelector('[data-slot="tool-approval"]')).toContainElement(input);
  });

  it("does not show the input once the approval is resolved", () => {
    const { container } = render(
      <ConfirmationView
        data={{
          ...fixture("approved"),
          toolName: "fs.delete",
          input: { path: "/tmp/cache" },
        }}
      />,
    );

    expect(screen.queryByText("Input")).not.toBeInTheDocument();
    expect(screen.queryByText("Tool: fs.delete")).not.toBeInTheDocument();
    expect(line(container)).toBeInTheDocument();
  });

  it("renders the request again for a new approval id", async () => {
    const user = userEvent.setup();
    const data = fixture("approval requested");
    const { rerender } = render(<ConfirmationView data={data} />);
    await user.click(screen.getByRole("button", { name: "Approve" }));

    rerender(<ConfirmationView data={{ ...data, id: "ap-999" }} />);
    expect(screen.getByRole("button", { name: "Approve" })).toBeEnabled();
  });
});
