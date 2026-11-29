import type { QueueData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import { getQueueSections, QueueView } from "../../src/elements/queue.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<QueueData>("queue");

function fixture(name: string): QueueData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No queue fixture "${name}"`);
  return found.data;
}

/** Section titles that render, and whether each starts expanded. */
const expected: Record<string, { sections: [string, boolean][] }> = {
  "mixed and streaming": {
    sections: [
      ["3 to do", true],
      ["1 completed", false],
    ],
  },
  "completed only": { sections: [["2 completed", false]] },
  empty: { sections: [] },
  unicode: {
    sections: [["2 to do", true]],
  },
};

const section = (title: string) => screen.getByRole("button", { name: title });

describe("getQueueSections", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it("puts in-progress items with the to-do list", () => {
    const { todo, completed } = getQueueSections(fixture("mixed and streaming").items);
    expect(todo.map((item) => item.id)).toEqual(["q2", "q3", "q4"]);
    expect(completed.map((item) => item.id)).toEqual(["q1"]);
  });
});

describe("QueueView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { container } = render(<QueueView data={data} className="custom" />);
    expect(container.firstElementChild).toHaveClass("aie", "custom");

    const sections = Array.from(container.querySelectorAll('[data-slot="queue-section"]'));
    expect(
      sections.map((el) => [
        el.querySelector('[data-slot="trace-collapsible-trigger"]')?.textContent,
        el.querySelector('[data-slot="trace-collapsible-trigger"]')?.getAttribute("aria-expanded"),
      ]),
    ).toEqual(expected[name]!.sections.map(([title, open]) => [title, String(open)]));
  });

  it("shows running only for in-progress items while streaming", async () => {
    const user = userEvent.setup();
    const data = fixture("mixed and streaming");
    const { rerender } = render(<QueueView data={data} />);

    const statusOf = (title: string) =>
      screen.getByText(title).closest('[data-slot="trace-line"]')?.getAttribute("data-status") ??
      undefined;

    expect(statusOf("Fix the flaky checkout test")).toBe("running");
    expect(statusOf("Add the CSV export button")).toBeUndefined();

    rerender(<QueueView data={{ ...data, streaming: false }} />);
    expect(statusOf("Fix the flaky checkout test")).toBeUndefined();

    await user.click(section("1 completed"));
    expect(statusOf("Update the README install steps")).toBeUndefined();
  });

  it("uses distinct icons for pending, in-progress and completed items", async () => {
    const user = userEvent.setup();
    const { container } = render(<QueueView data={fixture("mixed and streaming")} />);
    await user.click(section("1 completed"));

    const iconOf = (title: string) =>
      screen
        .getByText(title)
        .closest('[data-slot="trace-line"]')
        ?.querySelector('[data-slot="trace-icon"] svg')
        ?.getAttribute("class");

    expect(iconOf("Add the CSV export button")).toMatch(/circle/);
    expect(iconOf("Fix the flaky checkout test")).not.toEqual(iconOf("Add the CSV export button"));
    expect(iconOf("Update the README install steps")).not.toEqual(iconOf("Add the CSV export button"));
    expect(container.querySelectorAll('[data-slot="queue-section"]')).toHaveLength(2);
  });

  it("expands an item with a description and hides its description until then", async () => {
    const user = userEvent.setup();
    render(<QueueView data={fixture("mixed and streaming")} />);

    const description = "Pins the clock so the expiry check is stable.";
    expect(screen.queryByText(description)).not.toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Fix the flaky checkout test" }));
    expect(screen.getByText(description)).toBeVisible();
  });

  it("hides the to-do section when every item is completed", () => {
    render(<QueueView data={fixture("completed only")} />);
    expect(screen.queryByRole("button", { name: /to do/ })).not.toBeInTheDocument();
  });

  it("keeps the reader's section choice across rerenders", async () => {
    const user = userEvent.setup();
    const data = fixture("mixed and streaming");
    const { rerender } = render(<QueueView data={data} />);

    await user.click(section("3 to do"));
    rerender(<QueueView data={{ ...data, streaming: false }} />);
    expect(section("3 to do")).toHaveAttribute("aria-expanded", "false");
  });
});
