// Build non-TS assets into dist/: the precompiled stylesheet (renderer styles
// followed by compiled element styles) and the Tailwind source stylesheets.
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const src = join(here, "..", "src");
const dist = join(here, "..", "dist");
const styles = join(dist, "styles");
mkdirSync(styles, { recursive: true });

const require = createRequire(import.meta.url);
const manifest = require.resolve("@tailwindcss/cli/package.json");
const cli = join(dirname(manifest), require(manifest).bin.tailwindcss);
const compiled = join(styles, "compiled.tmp.css");
execFileSync(process.execPath, [cli, "-i", join(src, "styles", "build.css"), "-o", compiled], {
  stdio: "inherit",
});
// tw-animate-css and the vendored shadcn utilities read `--spacing` bare, and the
// precompiled sheet declares no theme variables.
const elements = readFileSync(compiled, "utf8").replaceAll("var(--spacing)", "var(--spacing, 0.25rem)");
writeFileSync(
  join(dist, "styles.css"),
  `${readFileSync(join(src, "styles.css"), "utf8")}\n${elements}`,
);
rmSync(compiled);

for (const name of ["tailwind.css", "elements.css", "shadcn.css", "tokens.css"]) {
  copyFileSync(join(src, "styles", name), join(styles, name));
}
console.log("aiux-web: styles.css and styles/ → dist/");
