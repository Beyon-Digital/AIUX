import type { SuggestionData } from "@beyond-digital/aiux-protocol-types/elements";
import { fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, describe, expect, it, vi } from "vitest";
import { SuggestionView } from "../../src/elements/suggestion.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<SuggestionData>("suggestion");

function fixture(name: string): SuggestionData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No suggestion fixture "${name}"`);
  return found.data;
}

const expected: Record<string, string[]> = {
  default: ["Explain this error", "Write a test", "Summarise the diff", "Find dead code"],
  "labels only": [
    "Résumer la PR 42",
    "Vérifier les dépendances 检查依赖",
    "Show the last deploy log for the staging environment",
  ],
  none: [],
};

const row = () => screen.getByRole("group", { name: "Suggestions" });

/** Fakes the scroll geometry of the row, which jsdom does not lay out. */
function setGeometry(el: HTMLElement, { scrollLeft, scrollWidth, clientWidth }: Record<string, number>) {
  Object.defineProperty(el, "scrollWidth", { configurable: true, value: scrollWidth });
  Object.defineProperty(el, "clientWidth", { configurable: true, value: clientWidth });
  Object.defineProperty(el, "scrollLeft", { configurable: true, writable: true, value: scrollLeft });
}

describe("SuggestionView", () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("renders $name", ({ name, data }) => {
    const labels = expected[name]!;
    const { container } = render(<SuggestionView data={data} className="custom" />);

    if (labels.length === 0) {
      expect(container).toBeEmptyDOMElement();
      return;
    }

    expect(row()).toHaveClass("aie", "custom");
    const buttons = screen.getAllByRole("button");
    expect(buttons.map((b) => b.textContent)).toEqual(labels);
    for (const button of buttons) {
      expect(button).toHaveAttribute("data-variant", "outline");
      expect(button).toHaveAttribute("data-size", "sm");
      expect(button).toHaveClass("shrink-0");
    }
  });

  it("emits the prompt of the pressed suggestion", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<SuggestionView data={fixture("default")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Write a test" }));

    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.suggestion.select",
          payload: {
            suggestionId: "sg2",
            prompt: "Write unit tests for the parser module.",
          },
        },
      ],
    ]);
  });

  it("uses the label as the prompt when there is none", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<SuggestionView data={fixture("labels only")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Résumer la PR 42" }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.suggestion.select", payload: { suggestionId: "sg1", prompt: "Résumer la PR 42" } }],
    ]);
  });

  it("is keyboard reachable", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<SuggestionView data={fixture("default")} onEvent={onEvent} />);

    await user.tab();
    expect(screen.getByRole("button", { name: "Explain this error" })).toHaveFocus();
    await user.keyboard("{Enter}");
    expect(onEvent).toHaveBeenCalledTimes(1);
  });

  it("fades only the edge that has more content", () => {
    const { container } = render(<SuggestionView data={fixture("default")} />);
    const el = row();
    expect(el).toHaveAttribute("data-fade-start", "false");
    expect(el).toHaveAttribute("data-fade-end", "false");
    expect(container.firstElementChild).toBe(el);

    setGeometry(el, { scrollLeft: 0, scrollWidth: 600, clientWidth: 300 });
    fireEvent.scroll(el);
    expect(el).toHaveAttribute("data-fade-start", "false");
    expect(el).toHaveAttribute("data-fade-end", "true");
    expect(el.style.maskImage).toContain("min(12%, 40px)");

    setGeometry(el, { scrollLeft: 300, scrollWidth: 600, clientWidth: 300 });
    fireEvent.scroll(el);
    expect(el).toHaveAttribute("data-fade-start", "true");
    expect(el).toHaveAttribute("data-fade-end", "false");

    setGeometry(el, { scrollLeft: 0, scrollWidth: 200, clientWidth: 300 });
    fireEvent.scroll(el);
    expect(el).toHaveAttribute("data-fade-start", "false");
    expect(el).toHaveAttribute("data-fade-end", "false");
    expect(el.style.maskImage).toBe("");
  });
});
