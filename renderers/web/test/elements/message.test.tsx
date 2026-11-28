import type { MessageData } from "@beyond-digital/aiux-protocol-types/elements";
import { act, fireEvent, render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { afterEach, describe, expect, it, vi } from "vitest";
import {
  getAttachmentDescription,
  getMessagePresentation,
  MessageView,
  type MessagePresentation,
} from "../../src/elements/message.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<MessageData>("message");

function fixture(name: string): MessageData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No message fixture "${name}"`);
  return found.data;
}

const expected: Record<string, MessagePresentation & { buttons: string[] }> = {
  "assistant streaming": {
    align: "start",
    variant: "ghost",
    actions: [],
    bubble: true,
    buttons: [],
  },
  "user with attachments": {
    align: "end",
    variant: "muted",
    actions: ["edit", "copy"],
    bubble: true,
    buttons: ["Open build.log", "Open dashboard-screenshot.png", "Edit", "Copy"],
  },
  "system error": {
    align: "start",
    variant: "ghost",
    actions: ["retry"],
    bubble: false,
    buttons: ["Retry", "Retry response"],
  },
  "assistant done": {
    align: "start",
    variant: "ghost",
    actions: ["copy", "retry", "good", "bad"],
    bubble: true,
    buttons: ["Copy", "Retry response", "Good response", "Bad response"],
  },
};

const slot = (container: HTMLElement, name: string) =>
  container.querySelector(`[data-slot="${name}"]`);

afterEach(() => {
  vi.useRealTimers();
});

describe("getMessagePresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("describes $name", ({ name, data }) => {
    const { buttons: _, ...presentation } = expected[name]!;
    expect(getMessagePresentation(data)).toEqual(presentation);
  });

  it("drops unknown and repeated actions", () => {
    const actions = ["copy", "share", "copy"] as NonNullable<MessageData["actions"]>;
    expect(getMessagePresentation({ ...fixture("assistant done"), actions }).actions).toEqual([
      "copy",
    ]);
  });

  it("describes each attachment state", () => {
    const base = { id: "a", name: "a.txt" };
    expect(getAttachmentDescription({ ...base, sizeBytes: 0 })).toBe("0 B");
    expect(getAttachmentDescription({ ...base, sizeBytes: 3_145_728 })).toBe("3.0 MB");
    expect(getAttachmentDescription({ ...base, state: "uploading", progress: 0.4 })).toBe(
      "Uploading 40%",
    );
    expect(getAttachmentDescription({ ...base, state: "processing" })).toBe("Processing");
    expect(getAttachmentDescription({ ...base, state: "error", errorText: "Too large" })).toBe(
      "Too large",
    );
    expect(getAttachmentDescription(base)).toBeUndefined();
  });
});

describe("MessageView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { align, variant, bubble, buttons } = expected[name]!;
    const { container } = render(<MessageView data={data} className="custom" />);

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(container.firstElementChild).toHaveAttribute("data-align", align);
    if (bubble) {
      expect(slot(container, "bubble")).toHaveAttribute("data-variant", variant);
      expect(slot(container, "bubble-content")).toHaveTextContent(
        data.text.replaceAll("`", ""),
      );
    } else {
      expect(slot(container, "bubble")).toBeNull();
    }
    expect(
      screen.queryAllByRole("button").map((b) => b.getAttribute("aria-label") ?? b.textContent),
    ).toEqual(buttons);
    if (data.avatarName) {
      expect(screen.getByRole("img", { name: data.avatarName })).toBeInTheDocument();
    }
    if (data.footer) expect(screen.getByText(data.footer)).toBeInTheDocument();
    if (data.errorText) {
      expect(screen.getByRole("alert")).toHaveTextContent(data.errorText);
    }
  });

  it("shows a caret only while streaming, even before the first text", () => {
    const data = fixture("assistant streaming");
    const caret = (container: HTMLElement) =>
      container.querySelector<HTMLElement>('[style*="--streamdown-caret"]');
    const { container, rerender } = render(<MessageView data={data} />);
    expect(caret(container)).not.toBeNull();

    rerender(<MessageView data={{ ...data, text: "" }} />);
    expect(slot(container, "bubble")).not.toBeNull();
    expect(caret(container)).not.toBeNull();

    rerender(<MessageView data={{ ...data, streaming: false }} />);
    expect(caret(container)).toBeNull();
  });

  it("opens an attachment", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<MessageView data={fixture("user with attachments")} onEvent={onEvent} />);
    expect(screen.getByText("47 KB")).toBeInTheDocument();
    expect(screen.getByText("Uploading 40%")).toBeInTheDocument();

    await user.click(screen.getByRole("button", { name: "Open build.log" }));
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.attachment.open", payload: { attachmentId: "f1" } }],
    ]);
  });

  it("emits each footer action and marks the feedback", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    const data = fixture("assistant done");
    render(
      <MessageView data={{ ...data, actions: [...data.actions!, "edit"] }} onEvent={onEvent} />,
    );
    const button = (name: string) => screen.getByRole("button", { name });
    expect(button("Good response")).toHaveAttribute("aria-pressed", "true");
    expect(button("Bad response")).toHaveAttribute("aria-pressed", "false");

    for (const name of ["Retry response", "Good response", "Bad response", "Edit"]) {
      await user.click(button(name));
    }
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.message.retry", payload: { messageId: "m4" } }],
      [{ action: "aiux.message.feedback", payload: { messageId: "m4", value: "good" } }],
      [{ action: "aiux.message.feedback", payload: { messageId: "m4", value: "bad" } }],
      [{ action: "aiux.message.edit", payload: { messageId: "m4" } }],
    ]);
  });

  it("retries after an error", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<MessageView data={fixture("system error")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Retry" }));
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.error.retry", payload: { messageId: "m3" } }],
    ]);
  });

  it("copies the text and shows the check for two seconds", async () => {
    vi.useFakeTimers();
    const writeText = vi.fn(() => Promise.resolve());
    Object.defineProperty(navigator, "clipboard", { value: { writeText }, configurable: true });
    const onEvent = vi.fn();
    const data = fixture("assistant done");
    const { rerender } = render(<MessageView data={data} onEvent={onEvent} />);

    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "Copy" }));
    });
    expect(writeText).toHaveBeenCalledWith(data.text);
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.message.copy", payload: { messageId: "m4" } }],
    ]);

    act(() => void vi.advanceTimersByTime(1999));
    expect(screen.getByRole("button", { name: "Copied" })).toBeInTheDocument();
    act(() => void vi.advanceTimersByTime(1));
    expect(screen.getByRole("button", { name: "Copy" })).toBeInTheDocument();

    // Another message starts uncopied.
    await act(async () => {
      fireEvent.click(screen.getByRole("button", { name: "Copy" }));
    });
    rerender(<MessageView data={{ ...data, id: "other" }} onEvent={onEvent} />);
    expect(screen.queryByRole("button", { name: "Copied" })).not.toBeInTheDocument();
  });

  it("shows citations as popovers and emits when the source is opened", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(
      <MessageView
        data={{ id: "c", role: "assistant", text: "Limits apply [docs](aiux-cite:s1)." }}
        sources={[{ id: "s1", url: "https://docs.example.dev/limits", title: "Limits" }]}
        onEvent={onEvent}
      />,
    );

    await user.click(screen.getByRole("button", { name: /Source:\s*docs/ }));
    await user.click(screen.getByRole("link", { name: "Limits, opens in a new tab" }));
    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.citation.open",
          payload: { sourceId: "s1", url: "https://docs.example.dev/limits" },
        },
      ],
    ]);
  });
});
