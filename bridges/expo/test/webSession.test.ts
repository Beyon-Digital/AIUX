import { existsSync, readFileSync } from "node:fs";

import { AiuxProtocolError, MockCore, wasmCore } from "@beyond-digital/aiux-core";
import { describe, expect, it, vi } from "vitest";

import { createSessionApi } from "../src/sessionApi";
import { createTransport } from "../src/transportApi";
import { resolveWebTheme } from "../src/elements/webTheme";
import { toWebTheme } from "../src/webConversationTheme";
import { createWebModule } from "../src/webModule";

const event = (sequence: number, type: string, payload: object) => ({
  eventId: `e${sequence}`,
  sessionId: "s1",
  sequence,
  timestamp: "2026-01-01T00:00:00Z",
  type,
  payload,
});

describe("web module", () => {
  it("creates a session once per id", async () => {
    const core = new MockCore();
    const module = createWebModule(() => Promise.resolve(core));
    const views: unknown[] = [];
    module.watchSession("s1", (view) => views.push(view));

    await module.createSession("s1", '{"sessionId":"s1"}');
    await module.createSession("s1", '{"sessionId":"s1"}');
    expect(views).toHaveLength(1);
  });

  it("reports failures with the native display strings", async () => {
    const core = new MockCore();
    core.dispatchBatch = () => {
      throw new AiuxProtocolError({
        kind: "sequenceGap",
        expected: 1,
        received: 2000,
      });
    };
    const module = createWebModule(() => Promise.resolve(core));
    const onError = vi.fn();
    module.watchErrors("s1", onError);

    await expect(module.dispatchBatch("s1", "[]")).rejects.toThrow(
      "sequence gap: expected 1, received 2000",
    );
    expect(onError).toHaveBeenCalledWith({
      code: "sequenceGap",
      message: "sequence gap: expected 1, received 2000",
    });
  });
});

const wasmDir = new URL("../../../bindings/wasm/js/wasm/", import.meta.url);

// Needs `pnpm --filter @beyond-digital/aiux-core build:wasm`.
describe.skipIf(!existsSync(new URL("aiux_wasm_bg.wasm", wasmDir)))(
  "web sessions over the wasm core",
  () => {
    it("streams, serializes, restores and resets", async () => {
      const glue = await import(
        /* @vite-ignore */ new URL("aiux_wasm.js", wasmDir).href
      );
      await glue.default({
        module_or_path: readFileSync(new URL("aiux_wasm_bg.wasm", wasmDir)),
      });
      const module = createWebModule(() => Promise.resolve(wasmCore(glue)));
      const api = createSessionApi(() => module);

      await api.createAIUXSession({ sessionId: "s1", title: "Web" });
      const seen: unknown[] = [];
      const views: unknown[] = [];
      module.watchSession("s1", (view) => {
        views.push(view);
        view.subscribe((snapshot) => seen.push(snapshot));
      });

      const transport = createTransport(module, "s1");
      transport.push(
        event(1, "message.created", {
          message: { id: "m1", role: "assistant", status: "streaming" },
        }),
      );
      transport.push(
        event(2, "part.added", {
          messageId: "m1",
          part: { id: "p1", type: "text", text: "Hel" },
        }),
      );
      transport.push(
        event(3, "text.delta", { messageId: "m1", partId: "p1", delta: "lo" }),
      );
      await transport.close();

      expect(JSON.stringify(seen.at(-1))).toContain("Hello");
      const saved = await api.serializeAIUXSession("s1");
      expect(JSON.parse(saved).protocolVersion).toBe("0.2");

      await api.resetAIUXSession("s1");
      expect(await api.getAIUXSnapshot("s1")).not.toHaveProperty("session");

      await api.restoreAIUXSession(saved);
      expect(views).toHaveLength(2);
      expect(await api.getAIUXSnapshot("s1")).toMatchObject({
        session: { title: "Web" },
      });
      await expect(api.dispatchAIUXBatch("s1", [{}])).rejects.toThrow(
        /^invalid event:/,
      );
    });
  },
);

describe("host fonts on web", () => {
  const fonts = {
    sans: { regular: "DMSans_400Regular", semibold: "DMSans_600SemiBold" },
    heading: "InstrumentSerif_400Regular",
    mono: "Menlo, monospace",
  };

  it("sets the conversation's type roles", () => {
    const typography = toWebTheme({ fonts }, false).typography;
    expect(typography?.body?.fontFamily).toMatch(/^"DMSans_400Regular", /);
    expect(typography?.label?.fontFamily).toBe(typography?.body?.fontFamily);
    expect(typography?.heading?.fontFamily).toMatch(/^"InstrumentSerif_400Regular", /);
    expect(typography?.title?.fontFamily).toBe(typography?.heading?.fontFamily);
    // A CSS list is passed through as written.
    expect(typography?.code?.fontFamily).toBe("Menlo, monospace");
  });

  it("sets the element views' font variables", () => {
    const { vars } = resolveWebTheme({ fonts }, false);
    expect(vars["--font-sans"]).toMatch(/^"DMSans_400Regular", /);
    expect(vars["--font-mono"]).toBe("Menlo, monospace");
  });

  it("changes nothing without fonts", () => {
    expect(toWebTheme({}, false).typography).toBeUndefined();
    expect(resolveWebTheme({}, false).vars["--font-sans"]).toBeUndefined();
  });
});

describe("toWebTheme", () => {
  it("maps native roles for the active scheme", () => {
    expect(
      toWebTheme(
        {
          colors: {
            dark: { muted: "#111111", mutedForeground: "#222222" },
          },
          spacing: { sm: 6 },
          motion: "reduced",
          density: "regular",
        },
        true,
      ),
    ).toEqual({
      colorScheme: "dark",
      colors: { muted: "#222222" },
      spacing: { sm: "6px" },
      radius: {},
      motion: { reduce: true, durationMs: 0 },
      density: "comfortable",
    });
  });

  it("lets a forced scheme win over the system", () => {
    expect(toWebTheme('{"colorScheme":"light"}', true).colorScheme).toBe(
      "light",
    );
  });
});
