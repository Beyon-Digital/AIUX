import type { ChainOfThoughtData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  ChainOfThoughtView,
  getChainOfThoughtPresentation,
  type ChainOfThoughtPresentation,
} from "../../src/elements/chain-of-thought.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ChainOfThoughtData>("chain-of-thought");

function fixture(name: string): ChainOfThoughtData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No chain-of-thought fixture "${name}"`);
  return found.data;
}

const expected: Record<string, ChainOfThoughtPresentation & { open: boolean; steps: number }> = {
  running: { title: "Researching", status: "running", open: true, steps: 3 },
  done: { title: "Researched in 3 steps", open: false, steps: 3 },
  error: { title: "Researched in 2 steps", open: true, steps: 2 },
  unicode: { title: "Researching", status: "running", open: true, steps: 2 },
};

const triggerLine = (container: HTMLElement) =>
  container.querySelector('[data-slot="trace-line"]');

describe("getChainOfThoughtPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { open: _open, steps: _steps, ...presentation } = expected[name]!;
    expect(getChainOfThoughtPresentation(data)).toEqual(presentation);
  });

  it("lets title override the derived one, keeping the running status", () => {
    expect(
      getChainOfThoughtPresentation({ ...fixture("running"), title: "Looking into it" }),
    ).toEqual({ title: "Looking into it", status: "running" });
  });

  it("uses the singular for one step", () => {
    expect(
      getChainOfThoughtPresentation({
        running: false,
        steps: [{ id: "s1", title: "Check", status: "complete" }],
      }),
    ).toEqual({ title: "Researched in 1 step" });
  });
});

describe("ChainOfThoughtView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, status, open, steps } = expected[name]!;
    const { container } = render(<ChainOfThoughtView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    const trigger = screen.getByRole("button", { name: title });
    expect(trigger).toHaveAttribute("aria-expanded", String(open));
    expect(triggerLine(container)?.getAttribute("data-status") ?? undefined).toBe(status);

    const rendered = container.querySelectorAll('[data-slot="chain-of-thought-step"]');
    expect(rendered).toHaveLength(open ? steps : 0);
  });

  it("shows each step with its status and detail when open", () => {
    const { container } = render(<ChainOfThoughtView data={fixture("running")} />);

    const lines = container.querySelectorAll('[data-slot="chain-of-thought-step"] [data-slot="trace-line"]');
    expect(lines[0]).toHaveAttribute("data-step-status", "complete");
    expect(lines[0]).not.toHaveAttribute("data-status");
    expect(lines[1]).toHaveAttribute("data-status", "running");
    expect(lines[2]).toHaveAttribute("data-status", "pending");
    expect(screen.getByText("Matched 4 files under src/middleware.")).toBeInTheDocument();
  });

  it("shows result badges for a step once expanded", async () => {
    const user = userEvent.setup();
    render(<ChainOfThoughtView data={fixture("done")} />);

    await user.click(screen.getByRole("button", { name: "Researched in 3 steps" }));
    expect(screen.getByText("eslint-plugin-import")).toBeInTheDocument();
    expect(screen.getByText("eslint-config-next")).toBeInTheDocument();
  });

  it("marks a failed step as an error", async () => {
    const user = userEvent.setup();
    const { container } = render(<ChainOfThoughtView data={fixture("error")} />);

    expect(screen.getByRole("button", { name: "Researched in 2 steps" })).toHaveAttribute(
      "aria-expanded",
      "true",
    );
    const failed = container.querySelector('[data-slot="trace-line"][data-step-status="error"]');
    expect(failed).toHaveAttribute("data-status", "error");
    expect(
      screen.getByText("The fetch timed out after 30 seconds. No content was returned."),
    ).toBeVisible();

    await user.click(screen.getByRole("button", { name: "Researched in 2 steps" }));
    expect(screen.queryByText("Look up the webhook signature format")).not.toBeInTheDocument();
  });

  it("follows the running state until the reader toggles", async () => {
    const user = userEvent.setup();
    const running = fixture("running");
    const { rerender } = render(<ChainOfThoughtView data={running} />);
    const trigger = () => screen.getByRole("button", { name: "Researching" });
    expect(trigger()).toHaveAttribute("aria-expanded", "true");

    await user.click(trigger());
    rerender(<ChainOfThoughtView data={{ ...running, running: false }} />);
    expect(screen.getByRole("button", { name: "Researched in 3 steps" })).toHaveAttribute(
      "aria-expanded",
      "false",
    );
  });
});
