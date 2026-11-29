import type { ContextData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  ContextView,
  getContextPresentation,
  type ContextPresentation,
} from "../../src/elements/context.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ContextData>("context");

function fixture(name: string): ContextData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No context fixture "${name}"`);
  return found.data;
}

const expected: Record<string, ContextPresentation> = {
  default: {
    title: "6% context",
    percent: 6,
    used: "12.3K",
    max: "200K",
    rows: [
      { label: "Input", value: "9.8K" },
      { label: "Output", value: "2.1K" },
      { label: "Reasoning", value: "400" },
      { label: "Cached", value: "6.5K" },
      { label: "Cost", value: "$0.0421" },
    ],
  },
  "near limit": {
    title: "92% context",
    percent: 92,
    used: "183.5K",
    max: "200K",
    rows: [
      { label: "Input", value: "170.2K" },
      { label: "Output", value: "13.3K" },
    ],
  },
  empty: { title: "0% context", percent: 0, used: "0", max: "200K", rows: [] },
  "no cost": {
    title: "13% context",
    percent: 13,
    used: "4.1K",
    max: "32K",
    rows: [
      { label: "Input", value: "3.9K" },
      { label: "Output", value: "196" },
    ],
  },
};

const meter = () => screen.getByRole("progressbar", { name: "Context used" });

describe("getContextPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    expect(getContextPresentation(data)).toEqual(expected[name]);
  });

  it("clamps usage to 0 to 100", () => {
    expect(getContextPresentation({ usedTokens: 300, maxTokens: 200 }).percent).toBe(100);
    expect(getContextPresentation({ usedTokens: -5, maxTokens: 200 }).percent).toBe(0);
  });

  it("reports zero when the maximum is unknown", () => {
    expect(getContextPresentation({ usedTokens: 10, maxTokens: 0 })).toMatchObject({
      percent: 0,
      title: "0% context",
    });
  });

  it("keeps zero counts as real output", () => {
    expect(
      getContextPresentation({ usedTokens: 1, maxTokens: 10, reasoningTokens: 0 }).rows,
    ).toEqual([{ label: "Reasoning", value: "0" }]);
  });
});

describe("ContextView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title } = expected[name]!;
    const { container } = render(<ContextView data={data} className="custom" />);

    const trigger = screen.getByRole("button", { name: title });
    expect(trigger).toBe(container.firstElementChild);
    expect(trigger).toHaveClass("aie", "custom");
    expect(trigger).toHaveAttribute("data-variant", "outline");
    expect(trigger).toHaveAttribute("data-size", "sm");
    // The card stays closed until the reader asks for it.
    expect(screen.queryByText("Context")).not.toBeInTheDocument();
  });

  it.each(cases)("shows the usage details for $name on hover", async ({ name, data }) => {
    const user = userEvent.setup();
    const { title, used, max, percent, rows } = expected[name]!;
    render(<ContextView data={data} />);

    await user.hover(screen.getByRole("button", { name: title }));

    expect(await screen.findByText("Context")).toBeInTheDocument();
    expect(screen.getByText(`${used} / ${max}`)).toBeInTheDocument();
    expect(meter()).toHaveAttribute("aria-valuenow", String(percent));
    for (const row of rows) {
      expect(screen.getByText(row.label)).toBeInTheDocument();
      expect(screen.getByText(row.value)).toBeInTheDocument();
    }
  });

  it("opens on keyboard focus", async () => {
    const user = userEvent.setup();
    render(<ContextView data={fixture("default")} />);

    await user.tab();
    expect(screen.getByRole("button", { name: "6% context" })).toHaveFocus();
    expect(await screen.findByText("Context")).toBeInTheDocument();
  });
});
