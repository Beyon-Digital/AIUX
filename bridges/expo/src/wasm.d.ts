// The wasm-bindgen glue only exists after `aiux-core`'s `build:wasm`; declaring
// it here keeps this package building without a Rust toolchain.
declare module "@beyond-digital/aiux-core/wasm" {
  import type { AiuxWasmModule } from "@beyond-digital/aiux-core";

  export default function init(input: {
    module_or_path: string;
  }): Promise<unknown>;
  export const createSession: AiuxWasmModule["createSession"];
  export const restoreSession: AiuxWasmModule["restoreSession"];
  export const dispatch: AiuxWasmModule["dispatch"];
  export const dispatchBatch: AiuxWasmModule["dispatchBatch"];
  export const snapshot: AiuxWasmModule["snapshot"];
  export const serialize: AiuxWasmModule["serialize"];
  export const reset: AiuxWasmModule["reset"];
}
