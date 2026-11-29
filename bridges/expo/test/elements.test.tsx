// @vitest-environment jsdom
import { act, type ReactNode } from "react";
import { createRoot, type Root } from "react-dom/client";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

import { parseContentHeight, parseElementEvent } from "../src/elements/events";
import type { NativeElementViewProps } from "../src/elements/ElementView";
import { AIChat, AIReasoning } from "../src/elements/index";

const native = vi.hoisted(() => ({
  renders: [] as unknown[],
  mounts: 0,
}));

vi.mock("expo", async () => {
  const { useEffect } = await import("react");
  return {
    requireOptionalNativeModule: () => ({}),
    requireNativeView: () =>
      function NativeElement(props: unknown) {
        native.renders.push(props);
        useEffect(() => {
          native.mounts += 1;
        }, []);
        return null;
      },
  };
});
vi.mock("react-native", () => ({ View: () => null }));

// jsdom provides it; the package itself compiles without the DOM library.
declare const document: {
  createElement(tag: "div"): Parameters<typeof createRoot>[0];
};
(globalThis as { IS_REACT_ACT_ENVIRONMENT?: boolean }).IS_REACT_ACT_ENVIRONMENT =
  true;

let root: Root;
beforeEach(() => {
  native.renders.length = 0;
  native.mounts = 0;
  root = createRoot(document.createElement("div"));
});
afterEach(() => act(() => root.unmount()));

const render = (node: ReactNode) => act(() => root.render(node));
const last = () => native.renders.at(-1) as NativeElementViewProps;
const eventOf = <T,>(nativeEvent: T) => ({ nativeEvent }) as never;

describe("parseElementEvent", () => {
  it("parses the payload", () => {
    expect(
      parseElementEvent({
        action: "aiux.file.select",
        payloadJson: '{"path":"src/a.ts"}',
      }),
    ).toEqual({ action: "aiux.file.select", payload: { path: "src/a.ts" } });
  });

  it.each([undefined, "", "{", "null", "[1]", '"text"', "3"])(
    "gives an empty payload for %j",
    (payloadJson) => {
      expect(parseElementEvent({ action: "a", payloadJson })).toEqual({
        action: "a",
        payload: {},
      });
    },
  );
});

describe("parseContentHeight", () => {
  it("accepts zero and positive heights", () => {
    expect(parseContentHeight({ width: 320, height: 0 })).toBe(0);
    expect(parseContentHeight({ width: 320, height: 40.5 })).toBe(40.5);
  });

  it.each([-1, Number.NaN, Number.POSITIVE_INFINITY])("rejects %d", (height) => {
    expect(parseContentHeight({ width: 320, height })).toBeUndefined();
  });
});

describe("native element wrappers", () => {
  const data = { text: "Reading the cache key." };

  it("send the element id, JSON data and theme to the native view", () => {
    render(<AIReasoning data={data} theme={{ colorScheme: "dark" }} />);
    expect(last()).toMatchObject({
      element: "reasoning",
      propsJson: JSON.stringify(data),
      theme: '{"colorScheme":"dark"}',
      sizing: "intrinsic",
    });
    expect(AIReasoning.displayName).toBe("AIReasoning");
  });

  it("report parsed events to onEvent", () => {
    const onEvent = vi.fn();
    render(<AIReasoning data={data} onEvent={onEvent} />);
    act(() =>
      last().onElementEvent?.(
        eventOf({
          action: "aiux.link.open",
          payloadJson: '{"url":"https://example.com"}',
        }),
      ),
    );
    expect(onEvent).toHaveBeenCalledWith({
      action: "aiux.link.open",
      payload: { url: "https://example.com" },
    });
  });

  it("apply the measured height, keeping the host style last", () => {
    const style = { marginTop: 8 };
    render(<AIReasoning data={data} style={style} />);
    expect(last().style).toEqual([undefined, style]);

    act(() => last().onContentSize?.(eventOf({ width: 320, height: 48 })));
    expect(last().style).toEqual([{ height: 48 }, style]);

    act(() => last().onContentSize?.(eventOf({ width: 320, height: -1 })));
    expect(last().style).toEqual([{ height: 48 }, style]);
  });

  it("ignore content size when filling, and remount on a sizing change", () => {
    render(<AIReasoning data={data} />);
    render(<AIReasoning data={data} sizing="fill" />);
    expect(native.mounts).toBe(2);
    act(() => last().onContentSize?.(eventOf({ width: 320, height: 48 })));
    expect(last().style).toEqual([{ flex: 1 }, undefined]);
  });

  it("fill by default for chat", () => {
    render(<AIChat data={{ messages: [] }} />);
    expect(last()).toMatchObject({ element: "chat", sizing: "fill" });
  });
});
