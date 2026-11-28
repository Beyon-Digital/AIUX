import type { TestResultsData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it } from "vitest";
import {
  formatTestDuration,
  getTestResultsPresentation,
  TestResultsView,
  type TestResultsPresentation,
} from "../../src/elements/test-results.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<TestResultsData>("test-results");

function fixture(name: string): TestResultsData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No test-results fixture "${name}"`);
  return found.data;
}

const expected: Record<string, TestResultsPresentation & { collapsible: boolean }> = {
  failed: { title: "Ran 4 tests, 2 failed", status: "error", collapsible: true },
  "passed with skipped": {
    title: "Ran 3 tests, 0 failed, 1 skipped",
    collapsible: true,
  },
  running: { title: "Ran 3 tests, 0 failed", status: "running", collapsible: true },
  empty: { title: "Ran 0 tests, 0 failed", collapsible: false },
};

// The accessible name also includes the duration, so match the title prefix.
const rootTrigger = (name: string) =>
  screen.getByRole("button", { name: (label: string) => label.startsWith(expected[name]!.title) });

describe("getTestResultsPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("summarises $name", ({ name, data }) => {
    const { collapsible: _, ...presentation } = expected[name]!;
    expect(getTestResultsPresentation(data)).toEqual(presentation);
  });
});

describe("formatTestDuration", () => {
  it("uses milliseconds below a second", () => {
    expect(formatTestDuration(42.4)).toBe("42 ms");
  });

  it("uses seconds above a second", () => {
    expect(formatTestDuration(8421)).toBe("8s");
    expect(formatTestDuration(65000)).toBe("1m 5s");
  });
});

describe("TestResultsView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { container } = render(<TestResultsView data={data} className="custom" />);
    const { title, status, collapsible } = expected[name]!;

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(container.querySelector('[data-slot="trace-line"]')?.getAttribute("data-status") ?? undefined).toBe(
      status,
    );
    if (collapsible) {
      expect(rootTrigger(name)).toHaveAttribute("aria-expanded", "false");
    } else {
      expect(screen.getByText(title)).toBeInTheDocument();
      expect(screen.queryByRole("button")).not.toBeInTheDocument();
    }
  });

  it("opens suites with failures and closes the rest", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("failed")} />);

    await user.click(rootTrigger("failed"));
    expect(
      screen.getByRole("button", { name: "src/checkout/cart.test.ts, 2 tests, 1 failed" }),
    ).toHaveAttribute("aria-expanded", "true");
    expect(
      screen.getByRole("button", { name: "src/orders/export.test.ts, 2 tests, 1 failed" }),
    ).toHaveAttribute("aria-expanded", "true");
  });

  it("closes a suite with no failures", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("passed with skipped")} />);

    await user.click(rootTrigger("passed with skipped"));
    expect(
      screen.getByRole("button", { name: "src/lib/format-date.test.ts, 3 tests, 0 failed" }),
    ).toHaveAttribute("aria-expanded", "false");
  });

  it("shows the error text of a failed test in a destructive block", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("failed")} />);

    await user.click(rootTrigger("failed"));
    await user.click(screen.getByRole("button", { name: /expires the cart after 30 minutes/ }));
    const error = screen.getByLabelText("Error");
    expect(error).toHaveTextContent("AssertionError: expected 'expired' to equal 'active'");
    expect(error.closest('[data-slot="code-block"]')).toHaveAttribute("data-variant", "destructive");
  });

  it("falls back to the error message when there is no stack", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("failed")} />);

    await user.click(rootTrigger("failed"));
    await user.click(screen.getByRole("button", { name: /skips rows with a null customer/ }));
    expect(screen.getByLabelText("Error")).toHaveTextContent("Received length: 0, expected length: 2");
  });

  it("marks statuses on each test line", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("passed with skipped")} />);
    await user.click(rootTrigger("passed with skipped"));
    await user.click(screen.getByRole("button", { name: "src/lib/format-date.test.ts, 3 tests, 0 failed" }));

    const statusOf = (name: string) =>
      screen.getByText(name).closest('[data-slot="trace-line"]')?.getAttribute("data-status");
    expect(statusOf("handles leap days on Windows")).toBe("pending");
    expect(statusOf("formats UTC dates")).toBeNull();
  });

  it("shows running tests with the running status", async () => {
    const user = userEvent.setup();
    render(<TestResultsView data={fixture("running")} />);
    await user.click(rootTrigger("running"));
    await user.click(screen.getByRole("button", { name: "src/search/index.test.ts, 3 tests, 0 failed" }));

    const line = screen.getByText("returns no results for empty input").closest('[data-slot="trace-line"]');
    expect(line).toHaveAttribute("data-status", "running");
  });

  it("keeps the reader's choice across rerenders", async () => {
    const user = userEvent.setup();
    const data = fixture("failed");
    const { rerender } = render(<TestResultsView data={data} />);

    await user.click(rootTrigger("failed"));
    rerender(<TestResultsView data={{ ...data, defaultOpen: false }} />);
    expect(rootTrigger("failed")).toHaveAttribute("aria-expanded", "true");
  });
});
