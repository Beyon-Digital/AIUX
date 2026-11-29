import type { PlanData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  getPlanPresentation,
  PlanView,
  type PlanPresentation,
} from "../../src/elements/plan.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<PlanData>("plan");

function fixture(name: string): PlanData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No plan fixture "${name}"`);
  return found.data;
}

const expected: Record<
  string,
  PlanPresentation & { steps: (string | undefined)[] }
> = {
  streaming: {
    title: "Plan: Migrate the billing webhooks",
    description: "1 of 3 done",
    status: "running",
    steps: [undefined, "running", "pending"],
  },
  complete: {
    title: "Plan: Rename the date helpers",
    description: "3 of 3 done",
    steps: [undefined, undefined, undefined],
  },
  error: {
    title: "Plan: Apply the orders schema change",
    description: "1 of 3 done",
    steps: [undefined, "error", "pending"],
  },
  unicode: {
    title: "Plan: Mise à jour du schéma 数据库更新",
    description: "1 of 2 done",
    steps: [undefined, "pending"],
  },
};

const trigger = (title: string) =>
  screen.getByRole("button", { name: (name: string) => name.startsWith(title) });

describe("getPlanPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { steps: _, ...presentation } = expected[name]!;
    expect(getPlanPresentation(data)).toEqual(presentation);
  });

  it("treats a missing streaming flag as settled", () => {
    expect(getPlanPresentation({ title: "x", steps: [] })).toEqual({
      title: "Plan: x",
      description: "0 of 0 done",
    });
  });
});

describe("PlanView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, description, status, steps } = expected[name]!;
    const { container } = render(<PlanView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(trigger(title)).toHaveTextContent(description);
    expect(trigger(title)).toHaveAttribute("aria-expanded", "true");
    expect(
      container.querySelector('[data-slot="trace-line"]')?.getAttribute("data-status") ??
        undefined,
    ).toBe(status);

    const stepLines = container.querySelectorAll('[data-slot="plan-step"] [data-slot="trace-line"]');
    expect(Array.from(stepLines, (line) => line.getAttribute("data-status") ?? undefined)).toEqual(
      steps,
    );
    for (const step of data.steps) {
      expect(screen.getByText(step.title)).toBeVisible();
    }
  });

  it("shows the description and step details", () => {
    render(<PlanView data={{ ...fixture("streaming"), description: "Move off polling" }} />);
    expect(screen.getByText("Move off polling")).toBeVisible();
    expect(screen.getByText("Verifying the HMAC header against the raw body.")).toBeVisible();
  });

  it("closes when the reader collapses it and keeps that choice on rerender", async () => {
    const user = userEvent.setup();
    const data = fixture("complete");
    const { rerender } = render(<PlanView data={data} />);

    await user.click(trigger(expected.complete!.title));
    expect(trigger(expected.complete!.title)).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByText("Rename formatDate to formatDateTime")).not.toBeInTheDocument();

    rerender(<PlanView data={{ ...data, streaming: true, steps: data.steps.slice(0, 1) }} />);
    expect(trigger("Plan: Rename the date helpers")).toHaveAttribute("aria-expanded", "false");
  });

  it("respects defaultOpen false until the reader opens it", async () => {
    const user = userEvent.setup();
    render(<PlanView data={{ ...fixture("complete"), defaultOpen: false }} />);
    expect(trigger(expected.complete!.title)).toHaveAttribute("aria-expanded", "false");

    await user.click(trigger(expected.complete!.title));
    expect(trigger(expected.complete!.title)).toHaveAttribute("aria-expanded", "true");
    expect(screen.getByText("Add a timezone test")).toBeVisible();
  });
});
