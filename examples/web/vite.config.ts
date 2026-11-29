import { fileURLToPath } from "node:url";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

const coreSrc = fileURLToPath(
  new URL("../../bindings/wasm/js/src/index.ts", import.meta.url),
);
const webSrc = fileURLToPath(
  new URL("../../renderers/web/src/index.ts", import.meta.url),
);
const elementsSrc = fileURLToPath(
  new URL("../../renderers/web/src/elements/index.ts", import.meta.url),
);
// Element styles are compiled by Tailwind, so both pages need the built sheet
// (`pnpm --filter @beyond-digital/aiux-web run build`).
const builtStyles = fileURLToPath(
  new URL("../../renderers/web/dist/styles.css", import.meta.url),
);
const galleryHtml = fileURLToPath(new URL("./gallery.html", import.meta.url));

// `--mode gallery` serves and builds the element gallery (gallery.html).
export default defineConfig(({ mode }) => {
  const gallery = mode === "gallery";

  return {
    plugins: [react()],
    resolve: {
      alias: [
        // Anchored exact matches — string finds prefix-match, which would
        // rewrite `@beyond-digital/aiux-core/wasm` subpath imports as well.
        {
          find: "@beyond-digital/aiux-web/styles.css",
          replacement: builtStyles,
        },
        { find: /^@beyond-digital\/aiux-web\/elements$/, replacement: elementsSrc },
        { find: /^@beyond-digital\/aiux-web$/, replacement: webSrc },
        { find: /^@beyond-digital\/aiux-core$/, replacement: coreSrc },
      ],
      dedupe: ["react", "react-dom"],
    },
    optimizeDeps: {
      // The wasm-bindgen glue and fixture JSON are imported dynamically/excluded
      // from prebundling so dev always sees the freshest pkg/ artifacts.
      exclude: ["@beyond-digital/aiux-core"],
    },
    build: gallery
      ? { outDir: "dist/gallery", rollupOptions: { input: galleryHtml } }
      : {},
  };
});
