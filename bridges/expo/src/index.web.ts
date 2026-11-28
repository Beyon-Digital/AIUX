/**
 * The web entry of `@beyond-digital/aiux-expo`, selected by the `browser`
 * export condition: the same API as the native entry, with the session running
 * in the wasm core and `@beyond-digital/aiux-web` rendering it.
 */
import {
  createTransport,
  type AIUXTransport,
  type AIUXTransportOptions,
} from "./transportApi";
import { webModule, webSessions } from "./webRuntime";

export { AIConversation } from "./AIConversation.web";
export type { AIConversationProps } from "./AIConversation";
export type { AIUXSessionBootstrap } from "./sessionApi";
export type { AIUXTransport, AIUXTransportPolicy } from "./transportApi";
export type * from "./types";

export const {
  createAIUXSession,
  dispatchAIUXBatch,
  getAIUXSnapshot,
  resetAIUXSession,
  restoreAIUXSession,
  serializeAIUXSession,
} = webSessions;

export function createAIUXTransport(
  sessionId: string,
  options?: AIUXTransportOptions,
): AIUXTransport {
  return createTransport(webModule, sessionId, options);
}

/** There is no native module on web. */
export function getNativeModule(): null {
  return null;
}
