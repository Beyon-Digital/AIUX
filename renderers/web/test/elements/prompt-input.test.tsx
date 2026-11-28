import type { PromptInputData } from "@beyond-digital/aiux-protocol-types/elements";
import { createEvent, fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, describe, expect, it, vi } from "vitest";
import {
  getPromptInputPresentation,
  PromptInputView,
  type PromptInputPresentation,
} from "../../src/elements/prompt-input.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<PromptInputData>("prompt-input");

function fixture(name: string): PromptInputData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No prompt-input fixture "${name}"`);
  return found.data;
}

type Expected = PromptInputPresentation & { button: string; enabled: boolean };

const placeholder = "Send a message";
const expected: Record<string, Expected> = {
  empty: { placeholder, submit: "send", button: "Send", enabled: false },
  "draft with attachment": { placeholder, submit: "send", button: "Send", enabled: true },
  submitted: { placeholder, submit: "sending", button: "Sending", enabled: false },
  streaming: { placeholder, submit: "stop", button: "Stop", enabled: true },
  disabled: {
    placeholder: "Sign in to send messages",
    submit: "send",
    button: "Send",
    enabled: false,
  },
};

const input = () => screen.getByRole<HTMLTextAreaElement>("textbox", { name: "Message" });
const send = () => screen.getByRole("button", { name: "Send" });
const file = new File(["x"], "notes.txt", { type: "text/plain" });
const transfer = { types: ["Files"], files: [file], dropEffect: "none" };

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("getPromptInputPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { button: _, enabled: __, ...presentation } = expected[name]!;
    expect(getPromptInputPresentation(data)).toEqual(presentation);
  });

  it("can send after an error", () => {
    expect(getPromptInputPresentation({ status: "error" }).submit).toBe("send");
  });
});

describe("PromptInputView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { placeholder, button, enabled } = expected[name]!;
    const { container } = render(<PromptInputView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(input()).toHaveValue(data.value);
    expect(input()).toHaveAttribute("placeholder", placeholder);
    expect(input().disabled).toBe(data.disabled ?? false);
    expect((screen.getByRole("button", { name: button }) as HTMLButtonElement).disabled).toBe(
      !enabled,
    );
    expect(screen.queryByRole("button", { name: "Attach files" }) !== null).toBe(
      data.canAttach,
    );
    expect(screen.queryByRole("button", { name: /^Model:/ }) !== null).toBe(
      data.modelSelector !== undefined,
    );
  });

  it("sends on Enter, clears the draft and keeps focus", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<PromptInputView data={fixture("empty")} onEvent={onEvent} />);

    await user.type(input(), "hi{Enter}");
    expect(input()).toHaveValue("");
    expect(input()).toHaveFocus();
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.composer.change", payload: { text: "h" } }],
      [{ action: "aiux.composer.change", payload: { text: "hi" } }],
      [
        {
          action: "aiux.composer.send",
          payload: { text: "hi", attachmentIds: [], modelId: "fast-1" },
        },
      ],
    ]);
  });

  it("sends attachments without text, with the effort when there is one", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    const data = fixture("draft with attachment");
    render(
      <PromptInputView
        data={{
          ...data,
          value: "",
          modelSelector: {
            models: [{ id: "m", name: "M" }],
            selectedModelId: "m",
            selectedEffortId: "high",
          },
        }}
        onEvent={onEvent}
      />,
    );

    await user.click(send());
    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.composer.send",
          payload: { text: "", attachmentIds: ["a1"], modelId: "m", effortId: "high" },
        },
      ],
    ]);
  });

  it("breaks the line on Shift+Enter and ignores blank drafts", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<PromptInputView data={{}} onEvent={onEvent} />);

    await user.type(input(), "{Enter}");
    expect(input()).toHaveValue("");
    await user.type(input(), "a{Shift>}{Enter}{/Shift}b");
    expect(input()).toHaveValue("a\nb");
    expect(onEvent.mock.calls.map(([e]) => e.action)).not.toContain("aiux.composer.send");
  });

  it.each([
    ["isComposing", { isComposing: true }],
    ["keyCode 229", { keyCode: 229 }],
  ])("never sends during IME composition (%s)", (_, init) => {
    const onEvent = vi.fn();
    render(<PromptInputView data={{ value: "にほん" }} onEvent={onEvent} />);

    expect(fireEvent.keyDown(input(), { key: "Enter", ...init })).toBe(true);
    expect(onEvent).not.toHaveBeenCalled();
    expect(input()).toHaveValue("にほん");
  });

  it("leaves return to the software keyboard on touch devices", () => {
    vi.stubGlobal("matchMedia", () => ({ matches: true }));
    const onEvent = vi.fn();
    render(<PromptInputView data={{ value: "hi" }} onEvent={onEvent} />);

    expect(fireEvent.keyDown(input(), { key: "Enter" })).toBe(true);
    expect(onEvent).not.toHaveBeenCalled();
  });

  it("clears on Escape", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<PromptInputView data={{ value: "hi" }} onEvent={onEvent} />);

    await user.type(input(), "{Escape}");
    expect(input()).toHaveValue("");
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.composer.change", payload: { text: "" } }],
    ]);
  });

  it("keeps the draft until the host changes the value", async () => {
    const user = userEvent.setup();
    const { rerender } = render(<PromptInputView data={{ value: "one" }} />);
    await user.type(input(), " two");

    rerender(<PromptInputView data={{ value: "one", status: "ready" }} />);
    expect(input()).toHaveValue("one two");
    rerender(<PromptInputView data={{}} />);
    expect(input()).toHaveValue("one two");
    rerender(<PromptInputView data={{ value: "three" }} />);
    expect(input()).toHaveValue("three");
  });

  it("does not send while busy", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<PromptInputView data={{ value: "hi", status: "streaming" }} onEvent={onEvent} />);

    await user.type(input(), "{Enter}");
    expect(input()).toHaveValue("hi");
    expect(onEvent).not.toHaveBeenCalled();
  });

  it("stops without sending, even when the host turns ready at once", async () => {
    const user = userEvent.setup();
    const data: PromptInputData = { value: "next", status: "streaming" };
    const onEvent = vi.fn((e: { action: string }) => {
      if (e.action === "aiux.composer.cancel") {
        rerender(<PromptInputView data={{ ...data, status: "ready" }} onEvent={onEvent} />);
      }
    });
    const { rerender } = render(<PromptInputView data={data} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Stop" }));
    expect(onEvent.mock.calls).toEqual([[{ action: "aiux.composer.cancel", payload: {} }]]);
    expect(input()).toHaveValue("next");
  });

  it("emits attach and remove, keeping focus in the composer", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<PromptInputView data={fixture("draft with attachment")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Attach files" }));
    await user.click(screen.getByRole("button", { name: "Remove orders-schema.sql" }));
    expect(input()).toHaveFocus();
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.composer.attach", payload: {} }],
      [{ action: "aiux.composer.attachment.remove", payload: { attachmentId: "a1" } }],
    ]);
  });

  it("reports pasted files", () => {
    const onFiles = vi.fn();
    render(<PromptInputView data={fixture("empty")} onFiles={onFiles} />);

    expect(fireEvent.paste(input(), { clipboardData: { files: [file] } })).toBe(false);
    expect(fireEvent.paste(input(), { clipboardData: { files: [] } })).toBe(true);
    expect(onFiles.mock.calls).toEqual([[[file]]]);
  });

  it("reports dropped files and marks the drag", () => {
    const onFiles = vi.fn();
    const { container } = render(
      <PromptInputView data={fixture("empty")} onFiles={onFiles} />,
    );
    const group = container.querySelector('[data-slot="input-group"]')!;

    fireEvent.dragEnter(group, { dataTransfer: transfer });
    expect(group).toHaveAttribute("data-dragging", "true");
    const drop = createEvent.drop(group, { dataTransfer: transfer });
    fireEvent(group, drop);
    expect(drop.defaultPrevented).toBe(true);
    expect(group).not.toHaveAttribute("data-dragging");
    expect(onFiles.mock.calls).toEqual([[[file]]]);
  });

  it.each([
    ["attaching is off", { canAttach: false }],
    ["disabled", { canAttach: true, disabled: true }],
  ])("ignores files when %s", (_, data) => {
    const onFiles = vi.fn();
    const { container } = render(<PromptInputView data={data} onFiles={onFiles} />);
    const group = container.querySelector('[data-slot="input-group"]')!;

    fireEvent.drop(group, { dataTransfer: transfer });
    fireEvent.paste(input(), { clipboardData: { files: [file] } });
    expect(onFiles).not.toHaveBeenCalled();
  });
});
