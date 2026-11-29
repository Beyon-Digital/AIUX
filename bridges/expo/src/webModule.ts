/**
 * The web counterpart of the native module: the same session surface over the
 * wasm core, plus the observation the web view needs. It mirrors the native
 * registries — a session is created on first use, `restore` replaces it, and a
 * rejected batch still republishes the snapshot.
 */
import {
  AiuxProtocolError,
  AiuxSession,
  type AiuxCore,
} from "@beyond-digital/aiux-core";

import type { AIUXModuleSpec } from "./AIUXNative";
import { PROTOCOL_VERSION } from "./sessionApi";
import type { AIUXErrorInfo } from "./types";

/** What the web renderer subscribes to (`AiuxSessionLike`). */
export interface WebSessionView {
  snapshot(): Record<string, unknown>;
  subscribe(listener: (snapshot: Record<string, unknown>) => void): () => void;
}

export interface AIUXWebModule extends AIUXModuleSpec {
  /**
   * Observe the session bound to `sessionId`: called now when it exists, then
   * on creation and again whenever `restore` replaces it.
   */
  watchSession(
    sessionId: string,
    listener: (view: WebSessionView) => void,
  ): () => void;
  /** Observe dispatch failures for `sessionId`. */
  watchErrors(
    sessionId: string,
    listener: (error: AIUXErrorInfo) => void,
  ): () => void;
}

interface Entry {
  session: AiuxSession;
  view: WebSessionView;
}

type Listeners<T> = Map<string, Set<(value: T) => void>>;

function listen<T>(
  map: Listeners<T>,
  sessionId: string,
  listener: (value: T) => void,
): () => void {
  const set = map.get(sessionId) ?? new Set();
  map.set(sessionId, set.add(listener));
  return () => {
    set.delete(listener);
  };
}

function emit<T>(map: Listeners<T>, sessionId: string, value: T): void {
  for (const listener of map.get(sessionId) ?? []) {
    try {
      listener(value);
    } catch (error) {
      // A listener bug must not fail a dispatch that already applied.
      setTimeout(() => {
        throw error;
      });
    }
  }
}

/** The native `AiuxError` display strings — the transport matches on them. */
function toModuleError(error: unknown): Error {
  if (!(error instanceof AiuxProtocolError)) {
    return error instanceof Error ? error : new Error(String(error));
  }
  const { kind, detail, expected, received } = error.payload;
  const message = {
    invalidEvent: `invalid event: ${detail}`,
    sequenceGap: `sequence gap: expected ${expected}, received ${received}`,
    unsupported: `unsupported semantics: ${detail}`,
    corruptState: `corrupt state: ${detail}`,
  }[kind];
  return Object.assign(new Error(message), { name: error.name, kind });
}

export function createWebModule(
  loadCore: () => Promise<AiuxCore>,
): AIUXWebModule {
  const entries = new Map<string, Entry>();
  const sessionListeners: Listeners<WebSessionView> = new Map();
  const snapshotListeners: Listeners<Record<string, unknown>> = new Map();
  const errorListeners: Listeners<AIUXErrorInfo> = new Map();

  function register(sessionId: string, session: AiuxSession): Entry {
    const view: WebSessionView = {
      // Resolved by id, so a view held across `restore` never reads a freed
      // session.
      snapshot: () => entries.get(sessionId)!.session.snapshot(),
      subscribe: (listener) =>
        listen(snapshotListeners, sessionId, listener),
    };
    const displaced = entries.get(sessionId);
    const entry = { session, view };
    entries.set(sessionId, entry);
    emit(sessionListeners, sessionId, view);
    displaced?.session.dispose();
    return entry;
  }

  async function open(sessionId: string, configJson?: string): Promise<Entry> {
    const core = await loadCore();
    return (
      entries.get(sessionId) ??
      register(
        sessionId,
        AiuxSession.create(
          core,
          configJson ?? { protocolVersion: PROTOCOL_VERSION, sessionId },
        ),
      )
    );
  }

  function publish(sessionId: string, session: AiuxSession): void {
    if (!snapshotListeners.get(sessionId)?.size) return;
    emit(snapshotListeners, sessionId, session.snapshot());
  }

  /** Run a mutation, republish either way, and report failures. */
  function mutate<T>(
    sessionId: string,
    session: AiuxSession,
    run: () => T,
  ): T {
    try {
      return run();
    } catch (thrown) {
      const error = toModuleError(thrown);
      emit(errorListeners, sessionId, {
        code: (error as Error & { kind?: string }).kind ?? error.name,
        message: error.message,
      });
      throw error;
    } finally {
      publish(sessionId, session);
    }
  }

  return {
    createSession: async (sessionId, configJson) => {
      await open(sessionId, configJson);
    },
    dispatchBatch: async (sessionId, eventsJson) => {
      const { session } = await open(sessionId);
      return mutate(sessionId, session, () =>
        session.dispatchBatch(eventsJson),
      );
    },
    serialize: async (sessionId) =>
      (await open(sessionId)).session.serialize(),
    restore: async (serializedJson) => {
      const core = await loadCore();
      let session: AiuxSession;
      try {
        session = AiuxSession.restore(core, serializedJson);
      } catch (error) {
        throw toModuleError(error);
      }
      const { sessionId } = JSON.parse(serializedJson) as {
        sessionId?: unknown;
      };
      if (typeof sessionId !== "string") {
        session.dispose();
        throw new Error("serialized session is missing sessionId");
      }
      register(sessionId, session);
    },
    reset: async (sessionId) => {
      const { session } = await open(sessionId);
      mutate(sessionId, session, () => session.reset());
    },
    snapshot: async (sessionId) =>
      JSON.stringify((await open(sessionId)).session.snapshot()),
    isNativeReady: () => false,
    // Native module events are view callbacks on web.
    addListener: () => ({ remove: () => {} }),
    watchSession: (sessionId, listener) => {
      const unlisten = listen(sessionListeners, sessionId, listener);
      const entry = entries.get(sessionId);
      if (entry) listener(entry.view);
      return unlisten;
    },
    watchErrors: (sessionId, listener) =>
      listen(errorListeners, sessionId, listener),
  };
}
