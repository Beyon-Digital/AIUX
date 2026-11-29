import type { TaskData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  getTaskPresentation,
  TaskView,
  type TaskPresentation,
} from "../../src/elements/task.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<TaskData>("task");

function fixture(name: string): TaskData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No task fixture "${name}"`);
  return found.data;
}

const expected: Record<string, TaskPresentation & { files: string[] }> = {
  running: {
    title: "Investigating flaky checkout tests",
    status: "running",
    autoOpen: true,
    files: ["src/checkout/clock.ts", "src/checkout/cart.test.ts", "src/checkout/expiry.ts"],
  },
  complete: {
    title: "Updated the lint config",
    autoOpen: false,
    files: [".eslintrc.cjs"],
  },
  error: {
    title: "Migrating the settings page",
    status: "error",
    autoOpen: true,
    files: ["src/settings/schema.ts"],
  },
  unicode: {
    title: "Mise à jour des traductions 翻译更新",
    status: "pending",
    autoOpen: true,
    files: ["locales/fr/messages.json"],
  },
};

const trigger = (title: string) => screen.getByRole("button", { name: title });

describe("getTaskPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { files: _, ...presentation } = expected[name]!;
    expect(getTaskPresentation(data)).toEqual(presentation);
  });

  it("lets defaultOpen override the status-based default", () => {
    expect(getTaskPresentation({ ...fixture("complete"), defaultOpen: true }).autoOpen).toBe(true);
    expect(getTaskPresentation({ ...fixture("running"), defaultOpen: false }).autoOpen).toBe(false);
  });
});

describe("TaskView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, status, autoOpen, files } = expected[name]!;
    const { container } = render(<TaskView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(trigger(title)).toHaveAttribute("aria-expanded", String(autoOpen));
    expect(
      container.querySelector('[data-slot="trace-line"]')?.getAttribute("data-status") ??
        undefined,
    ).toBe(status);

    if (autoOpen) {
      for (const item of data.items) expect(screen.getByText(item.title)).toBeVisible();
      for (const file of files) expect(screen.getByText(file)).toBeVisible();
    } else {
      expect(screen.queryByText(data.items[0]!.title)).not.toBeInTheDocument();
    }
  });

  it("shows each item's status and icon", () => {
    const { container } = render(<TaskView data={fixture("running")} />);

    const lines = Array.from(
      container.querySelectorAll('[data-slot="task-item"] [data-slot="trace-line"]'),
    );
    expect(lines.map((line) => line.getAttribute("data-status") ?? undefined)).toEqual([
      undefined,
      undefined,
      "running",
    ]);
    expect(lines[0]!.querySelector("svg")).toBeInTheDocument();
  });

  it("renders file names as badges under their item", () => {
    const { container } = render(<TaskView data={fixture("running")} />);
    const item = container.querySelector('[data-slot="task-item"]:nth-child(3)');
    expect(item).toHaveTextContent("src/checkout/cart.test.ts");
    expect(item).toHaveTextContent("src/checkout/expiry.ts");
  });

  it("closes a finished list until the reader opens it", async () => {
    const user = userEvent.setup();
    render(<TaskView data={fixture("complete")} />);

    await user.click(trigger("Updated the lint config"));
    expect(screen.getByText("Enable the import order rule")).toBeVisible();
    expect(trigger("Updated the lint config")).toHaveAttribute("aria-expanded", "true");
  });

  it("keeps the reader's choice when the status changes", async () => {
    const user = userEvent.setup();
    const data = fixture("running");
    const { rerender } = render(<TaskView data={data} />);

    await user.click(trigger("Investigating flaky checkout tests"));
    rerender(<TaskView data={{ ...data, status: "complete" }} />);
    const { title } = expected.running!;
    expect(trigger(title)).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByText("Find tests that use the shared clock")).not.toBeInTheDocument();
  });
});
