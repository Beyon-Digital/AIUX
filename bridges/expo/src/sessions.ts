import { getNativeModule } from "./AIUXNative";
import { createSessionApi } from "./sessionApi";

export type { AIUXSessionBootstrap } from "./sessionApi";

function requireNative() {
  const native = getNativeModule();
  if (!native) {
    throw new Error(
      "@beyond-digital/aiux-expo: native module not linked. " +
        "Run `expo prebuild` (or open the app in a dev client build).",
    );
  }
  return native;
}

export const {
  createAIUXSession,
  dispatchAIUXBatch,
  serializeAIUXSession,
  restoreAIUXSession,
  resetAIUXSession,
  getAIUXSnapshot,
} = createSessionApi(requireNative);
