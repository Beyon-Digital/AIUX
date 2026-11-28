import type { CheckpointData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { CheckpointView } from "../../src/elements/checkpoint.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<CheckpointData>("checkpoint");

// Popper (tooltip content) measures with ResizeObserver, which jsdom lacks.
beforeAll(() => {
  vi.stubGlobal(
    "ResizeObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});

afterAll(() => {
  vi.unstubAllGlobals();
});

const expected: Record<string, { label: string; id: string }> = {
  default: { label: "Before refactoring the auth module", id: "cp-01" },
  "long label": {
    label:
      "After the first migration run, before rewriting the billing webhook handler and updating the fixtures that depend on it",
    id: "cp-02",
  },
  unicode: { label: "Avant la migration du schéma 数据库迁移前", id: "cp-03" },
};

describe("CheckpointView", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("renders $name", ({ name, data }) => {
    const { label } = expected[name]!;
    const { container } = render(<CheckpointView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(container.firstElementChild).toHaveAttribute("data-variant", "separator");
    expect(screen.getByText(label)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Restore" })).toBeEnabled();
    // The bookmark is decorative.
    expect(container.querySelector('[data-slot="checkpoint-icon"]')).toHaveAttribute(
      "aria-hidden",
      "true",
    );
  });

  it.each(cases)("emits the checkpoint id on restore for $name", async ({ name, data }) => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<CheckpointView data={data} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Restore" }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.checkpoint.restore", payload: { checkpointId: expected[name]!.id } }],
    ]);
  });

  it("explains the restore action in a tooltip", async () => {
    const user = userEvent.setup();
    render(<CheckpointView data={cases[0]!.data} />);

    await user.hover(screen.getByRole("button", { name: "Restore" }));
    expect(await screen.findByRole("tooltip")).toHaveTextContent("Restore to this point");
  });

  it("renders without an onEvent handler", async () => {
    const user = userEvent.setup();
    render(<CheckpointView data={cases[0]!.data} />);
    await user.click(screen.getByRole("button", { name: "Restore" }));
    expect(screen.getByText(expected.default!.label)).toBeInTheDocument();
  });
});
