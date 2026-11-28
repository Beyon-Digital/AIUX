/**
 * Loads the wasm core for web. The `.wasm` file is a Metro asset, so the app's
 * `metro.config.js` needs `config.resolver.assetExts.push("wasm")`.
 */
import { wasmCore, type AiuxCore } from "@beyond-digital/aiux-core";
import init, * as wasm from "@beyond-digital/aiux-core/wasm";

import { createSessionApi } from "./sessionApi";
import { createWebModule } from "./webModule";

declare const require: (id: string) => unknown;

let loading: Promise<AiuxCore> | undefined;

async function instantiate(): Promise<AiuxCore> {
  const asset = require("@beyond-digital/aiux-core/wasm/aiux_wasm_bg.wasm");
  // Metro resolves an asset to its URL, or to `{ uri }`.
  const url =
    typeof asset === "string" ? asset : (asset as { uri: string }).uri;
  await init({ module_or_path: url });
  return wasmCore(wasm);
}

/** One instantiation per page; a failed load is retried on the next call. */
function loadCore(): Promise<AiuxCore> {
  loading ??= instantiate().catch((error: unknown) => {
    loading = undefined;
    throw error;
  });
  return loading;
}

export const webModule = createWebModule(loadCore);

/** One instance, so the view and the host share the per-session create lock. */
export const webSessions = createSessionApi(() => webModule);
