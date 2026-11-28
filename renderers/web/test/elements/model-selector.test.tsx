import type { ModelSelectorData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getModelSelectorPresentation,
  ModelSelectorView,
} from "../../src/elements/model-selector.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<ModelSelectorData>("model-selector");

function fixture(name: string): ModelSelectorData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No model-selector fixture "${name}"`);
  return found.data;
}

const expected: Record<string, { title: string; providers: string[]; effort?: string }> = {
  default: { title: "Fast", providers: ["Acme AI", "On device"], effort: "Medium" },
  "no effort": { title: "Deep", providers: ["Acme AI"] },
  unicode: { title: "Modèle compact 小型", providers: ["Équipe ML"], effort: "Faible 低" },
};

describe("getModelSelectorPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { title, providers, effort } = expected[name]!;
    const presentation = getModelSelectorPresentation(data);
    expect(presentation.title).toBe(title);
    expect(presentation.groups.map((g) => g.provider)).toEqual(providers);
    expect(presentation.effortTitle).toBe(effort);
  });

  it("handles an unknown selection and a model without a provider", () => {
    expect(
      getModelSelectorPresentation({
        models: [{ id: "a", name: "A" }],
        selectedModelId: "gone",
        efforts: [{ id: "low", label: "Low" }],
      }),
    ).toEqual({
      title: "Select model",
      groups: [{ models: [{ id: "a", name: "A" }] }],
      effortTitle: "Select effort",
    });
  });
});

describe("ModelSelectorView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, effort } = expected[name]!;
    const { container } = render(<ModelSelectorView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(screen.getByRole("button", { name: `Model: ${title}` })).toHaveAttribute(
      "aria-expanded",
      "false",
    );
    expect(screen.getAllByRole("button")).toHaveLength(effort ? 2 : 1);
    if (effort) {
      expect(screen.getByRole("button", { name: `Effort: ${effort}` })).toBeEnabled();
    }
  });

  it("renders nothing without models", () => {
    const { container } = render(
      <ModelSelectorView data={{ models: [], selectedModelId: "" }} />,
    );
    expect(container).toBeEmptyDOMElement();
  });

  it("checks the selected model and emits the chosen one", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<ModelSelectorView data={fixture("default")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Model: Fast" }));
    expect(screen.getByText("On device")).toBeInTheDocument();
    expect(screen.getByRole("menuitemradio", { name: /^Fast/ })).toBeChecked();
    await user.click(screen.getByRole("menuitemradio", { name: "Local 7B" }));

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.model.select", payload: { modelId: "local-7b" } }],
    ]);
    // The host owns the selection.
    expect(screen.getByRole("button", { name: "Model: Fast" })).toBeInTheDocument();
  });

  it("emits the chosen effort from the keyboard", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<ModelSelectorView data={fixture("default")} onEvent={onEvent} />);

    screen.getByRole("button", { name: "Effort: Medium" }).focus();
    await user.keyboard("{Enter}");
    expect(screen.getByRole("menuitemradio", { name: "Medium" })).toBeChecked();
    await user.keyboard("{ArrowDown}{ArrowDown}{Enter}");

    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.effort.select", payload: { effortId: "high" } }],
    ]);
  });

  it("disables both triggers", () => {
    render(<ModelSelectorView data={fixture("default")} disabled />);
    for (const button of screen.getAllByRole("button")) expect(button).toBeDisabled();
  });
});
