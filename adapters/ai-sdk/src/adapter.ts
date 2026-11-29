import type { AiuxError, AiuxEvent, Tool } from "@beyond-digital/aiux-protocol-types";
import {
  createEventFactory,
  isTerminalEvent,
  type AdapterIssue,
  type EventBatchSource,
  type EventFactory,
  type NormalizeTarget,
} from "@beyond-digital/aiux-transport-js";

/**
 * Structural shape of a Vercel AI SDK stream part — accepts both the
 * `TextStreamPart`/`StreamPart` family (`text-delta`, `tool-call`,
 * `tool-result`, `finish`, `error`) and the v5 `UIMessageChunk` family
 * (`text-delta`, `tool-input-*`, `tool-output-*`, `finish`, `error`). The
 * `ai` package itself is intentionally not a dependency — anything shaped
 * like this is accepted.
 */
export interface AiSdkStreamPart {
  type: string;
  [key: string]: unknown;
}

export interface AiSdkAdapterOptions {
  /** Session the minted envelopes belong to. */
  sessionId: string;
  /** Ids mapped events point at (run/message/part). */
  target: NormalizeTarget;
  /** Factory override (e.g. to resume sequence). One is created otherwise. */
  factory?: EventFactory;
  /**
   * Called for parts this adapter doesn't map (`start`, `start-step`,
   * `finish-step`, `text-start`, `text-end`, `source-document`, `file`,
   * `data-*`) and for reasoning/source parts it has to drop.
   */
  onIssue?: (issue: AdapterIssue) => void;
}

const isRecord = (v: unknown): v is Record<string, unknown> =>
  typeof v === "object" && v !== null && !Array.isArray(v);

const firstString = (...vals: unknown[]): string | undefined => {
  for (const v of vals) if (typeof v === "string" && v.length > 0) return v;
  return undefined;
};

const asError = (v: unknown, fallback: string): AiuxError => {
  if (isRecord(v) && typeof v["code"] === "string" && typeof v["message"] === "string") {
    return v as unknown as AiuxError;
  }
  return { code: "stream_error", message: typeof v === "string" ? v : fallback };
};

const toolIdOf = (part: AiSdkStreamPart, fallbackSeq: number): string =>
  firstString(part["toolCallId"], part["toolId"], part["id"]) ?? `tool-${fallbackSeq}`;

/** What a stream must remember between parts. */
interface StreamState {
  /** Reasoning blocks still streaming, keyed by message + AI SDK block id. */
  reasoning: Map<string, { messageId: string; partId: string; text: string }>;
  /** Part ids already minted — the reducer rejects a repeat within a message. */
  partIds: Set<string>;
  /** Sources already cited, keyed by message + source id + url. */
  sources: Set<string>;
}

// Keyed by factory so standalone `mapAiSdkPart` callers keep state across
// calls without having to thread it through themselves.
const streamStates = new WeakMap<EventFactory, StreamState>();

const stateOf = (factory: EventFactory): StreamState => {
  let state = streamStates.get(factory);
  if (state === undefined) {
    state = { reasoning: new Map(), partIds: new Set(), sources: new Set() };
    streamStates.set(factory, state);
  }
  return state;
};

const keyOf = (...segments: string[]): string => JSON.stringify(segments);

/** `base`, suffixed if needed — block ids restart on every AI SDK step. */
const freshPartId = (state: StreamState, messageId: string, base: string): string => {
  let id = base;
  for (let n = 2; state.partIds.has(keyOf(messageId, id)); n += 1) id = `${base}-${n}`;
  state.partIds.add(keyOf(messageId, id));
  return id;
};

/** Mark every open reasoning part done — a stream can end mid-block. */
const sealReasoning = (factory: EventFactory): AiuxEvent[] => {
  const state = stateOf(factory);
  const events = [...state.reasoning.values()].map(({ messageId, partId, text }) =>
    factory.partUpdated(messageId, partId, {
      type: "reasoning",
      id: partId,
      text,
      state: "done",
    }),
  );
  state.reasoning.clear();
  return events;
};

/**
 * Map one AI SDK stream part → AIUX events. Returns [] for parts the
 * protocol has no event for (they're reported via `onIssue`). Reasoning and
 * source parts are tracked per `factory`.
 */
export function mapAiSdkPart(
  part: AiSdkStreamPart,
  factory: EventFactory,
  target: NormalizeTarget,
  onIssue: (issue: AdapterIssue) => void,
): AiuxEvent[] {
  const skip = (reason: string): AiuxEvent[] => {
    onIssue({ kind: "unhandled", reason, raw: part.type });
    return [];
  };

  /** The open reasoning block for `part`, opening one if necessary. */
  const openReasoning = (events: AiuxEvent[]) => {
    const state = stateOf(factory);
    const blockId = firstString(part["id"]) ?? "0";
    const key = keyOf(target.messageId, blockId);
    let open = state.reasoning.get(key);
    if (open === undefined) {
      const partId = freshPartId(state, target.messageId, `reasoning-${blockId}`);
      open = { messageId: target.messageId, partId, text: "" };
      state.reasoning.set(key, open);
      events.push(
        factory.partAdded(target.messageId, {
          type: "reasoning",
          id: partId,
          text: "",
          state: "streaming",
        }),
      );
    }
    return open;
  };

  switch (part.type) {
    case "reasoning-start": {
      const events: AiuxEvent[] = [];
      openReasoning(events);
      return events.length > 0 ? events : skip("duplicate-reasoning-start");
    }
    case "reasoning-delta": {
      const delta = firstString(part["delta"], part["textDelta"], part["text"]);
      if (delta === undefined) return skip("missing-delta");
      const events: AiuxEvent[] = [];
      const open = openReasoning(events);
      open.text += delta;
      events.push(factory.textDelta(open.messageId, open.partId, delta));
      return events;
    }
    case "reasoning-end": {
      const state = stateOf(factory);
      const key = keyOf(target.messageId, firstString(part["id"]) ?? "0");
      const open = state.reasoning.get(key);
      if (open === undefined) return skip("unknown-reasoning");
      state.reasoning.delete(key);
      return [
        factory.partUpdated(open.messageId, open.partId, {
          type: "reasoning",
          id: open.partId,
          text: open.text,
          state: "done",
        }),
      ];
    }
    case "source-url": {
      const url = firstString(part["url"]);
      if (url === undefined) return skip("missing-url");
      const state = stateOf(factory);
      const sourceId = firstString(part["sourceId"], part["id"]) ?? url;
      const key = keyOf(target.messageId, sourceId, url);
      if (state.sources.has(key)) return skip("duplicate-source");
      state.sources.add(key);
      const title = firstString(part["title"]);
      return [
        factory.partAdded(target.messageId, {
          type: "citation",
          id: freshPartId(state, target.messageId, `source-${sourceId}`),
          citation: { id: sourceId, uri: url, ...(title !== undefined && { title }) },
        }),
      ];
    }
    case "text-delta": {
      const delta = firstString(part["delta"], part["textDelta"], part["text"]);
      if (delta === undefined) return skip("missing-delta");
      return [factory.textDelta(target.messageId, target.partId, delta)];
    }
    // v4 tool-call / v5 tool-input-available → tool.started
    case "tool-call":
    case "tool-input-available": {
      const tool: Tool = {
        id: toolIdOf(part, factory.peekSequence()),
        name: firstString(part["toolName"], part["name"]) ?? "tool",
        status: "running",
        ...(part["args"] !== undefined && { input: part["args"] }),
        ...(part["input"] !== undefined && { input: part["input"] }),
      };
      return [factory.toolStarted(tool)];
    }
    // v5 tool-input-start: call begins, args stream in later.
    case "tool-input-start": {
      const tool: Tool = {
        id: toolIdOf(part, factory.peekSequence()),
        name: firstString(part["toolName"], part["name"]) ?? "tool",
        status: "running",
      };
      return [factory.toolStarted(tool)];
    }
    // v4 tool-result / v5 tool-output-available → tool.completed
    case "tool-result":
    case "tool-output-available": {
      const result = part["result"] ?? part["output"];
      return [factory.toolCompleted(toolIdOf(part, factory.peekSequence()), result)];
    }
    case "tool-error":
    case "tool-output-error": {
      const error = asError(part["error"] ?? part["errorText"], "tool error");
      return [factory.toolFailed(toolIdOf(part, factory.peekSequence()), error)];
    }
    // Run lifecycle.
    case "finish":
      return [
        ...sealReasoning(factory),
        factory.runCompleted(target.runId, {
          ...(part["finishReason"] !== undefined && { finishReason: part["finishReason"] }),
          ...(part["usage"] !== undefined && { usage: part["usage"] }),
        }),
      ];
    case "error": {
      const raw = part["error"];
      const message =
        firstString(part["errorText"]) ??
        (raw instanceof Error ? raw.message : undefined) ??
        (typeof raw === "string" ? raw : "ai-sdk stream error");
      return [
        ...sealReasoning(factory),
        factory.runFailed(target.runId, {
          code: "stream_error",
          message,
          ...(isRecord(raw) && raw["code"] !== undefined ? { detail: raw } : {}),
        }),
      ];
    }
    case "abort":
      return [
        ...sealReasoning(factory),
        factory.runCancelled(target.runId, firstString(part["reason"])),
      ];
    // Lifecycle/structural parts the protocol doesn't model — informational.
    case "start":
    case "start-step":
    case "finish-step":
    case "text-start":
    case "text-end":
    case "message-metadata":
      return skip("no-protocol-event");
    default:
      return skip("unhandled-part");
  }
}

/**
 * Adapt an AI SDK stream (`streamText().fullStream`, `UIMessageStream`, or
 * any `AsyncIterable` of part-shaped objects) into `AIUXEvent[]` batches —
 * one batch per mapped part. Pair with `streamToBatches` to re-chunk for
 * `dispatchBatch`.
 */
export function createAiSdkAdapter(
  stream: AsyncIterable<AiSdkStreamPart>,
  options: AiSdkAdapterOptions,
): EventBatchSource {
  const onIssue = options.onIssue ?? (() => undefined);
  const factory = options.factory ?? createEventFactory(options.sessionId);
  const streamRef = stream;

  async function* iterate(): AsyncGenerator<AiuxEvent[]> {
    // v5 streams tool-input-start → tool-input-delta* → tool-input-available.
    // `tool.started` must fire exactly once per call (the core reducer
    // rejects a second start for the same tool id), so starts are buffered
    // and emitted when tool-input-available lands with the full input — or
    // flushed early when another part references the call, a terminal part
    // arrives, or the stream ends.
    const pendingStarts = new Map<string, Tool>();
    const flush = function* (onlyId?: string): Generator<AiuxEvent[]> {
      for (const [id, tool] of pendingStarts) {
        if (onlyId !== undefined && id !== onlyId) continue;
        pendingStarts.delete(id);
        yield [factory.toolStarted(tool)];
      }
    };
    for await (const part of streamRef) {
      let current = part;
      if (current.type === "tool-input-start") {
        const id = toolIdOf(current, factory.peekSequence());
        pendingStarts.set(id, {
          id,
          name: firstString(current["toolName"], current["name"]) ?? "tool",
          status: "running",
        });
        continue;
      }
      if (current.type === "tool-input-available") {
        const id = toolIdOf(current, factory.peekSequence());
        const pending = pendingStarts.get(id);
        if (pending !== undefined) {
          pendingStarts.delete(id);
          if (firstString(current["toolName"], current["name"]) === undefined) {
            current = { ...current, toolName: pending.name };
          }
        }
      } else if (current.type === "tool-input-delta") {
        // Argument fragments belong to the buffered start — the complete
        // input arrives in `tool-input-available`. Flushing the pending
        // start here would mint a second `tool.started` when `available`
        // lands (the reducer rejects duplicates for the same tool id).
        continue;
      } else if (current.type.startsWith("tool-")) {
        yield* flush(toolIdOf(current, factory.peekSequence()));
      } else if (
        current.type === "finish" ||
        current.type === "error" ||
        current.type === "abort"
      ) {
        yield* flush();
      }
      const events = mapAiSdkPart(current, factory, options.target, onIssue);
      if (events.length > 0) yield events;
      if (events.some(isTerminalEvent)) return;
    }
    yield* flush();
    const sealed = sealReasoning(factory);
    if (sealed.length > 0) yield sealed;
  }

  let iterator: AsyncGenerator<AiuxEvent[]> | undefined;
  return {
    [Symbol.asyncIterator]() {
      iterator ??= iterate();
      return iterator;
    },
    close() {
      void iterator?.return(undefined).catch(() => undefined);
    },
  };
}
