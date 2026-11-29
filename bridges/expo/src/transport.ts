import { getNativeModule } from "./AIUXNative";
import {
  createTransport,
  type AIUXTransport,
  type AIUXTransportOptions,
} from "./transportApi";

export type { AIUXTransport, AIUXTransportPolicy } from "./transportApi";

/**
 * Create an `EventBuffer`-backed transport for a session already created via
 * `createAIUXSession` (or restored via `restoreAIUXSession`).
 *
 * `onDispatch` receives each parsed `DispatchReport`; `policy.onFlushError`
 * receives sink/dispatch failures (buffer policy errors still propagate to
 * the caller of `push`/`flush`).
 */
export function createAIUXTransport(
  sessionId: string,
  options?: AIUXTransportOptions,
): AIUXTransport {
  const native = getNativeModule();
  if (!native) {
    throw new Error(
      "@beyond-digital/aiux-expo: native module not linked. " +
        "Run `expo prebuild` (or open the app in a dev client build).",
    );
  }
  return createTransport(native, sessionId, options);
}
