import type { AIUXFontFamily, AIUXFonts } from "./types.js";

/** The regular face of a family; on web CSS picks or synthesizes the weights. */
function regular(family: AIUXFontFamily | undefined): string | undefined {
  const name = typeof family === "string" ? family : family?.regular;
  return name?.trim() ? name.trim() : undefined;
}

/** One registered name becomes a quoted family with a system fallback. A CSS list is kept. */
function cssFamily(family: AIUXFontFamily | undefined, fallback: string): string | undefined {
  const name = regular(family);
  if (name === undefined) return undefined;
  return /[",]/.test(name) ? name : `"${name}", ${fallback}`;
}

const SANS_FALLBACK = "ui-sans-serif, system-ui, sans-serif";
const MONO_FALLBACK = "ui-monospace, Menlo, monospace";

export function cssFonts(fonts: AIUXFonts | undefined): {
  sans: string | undefined;
  heading: string | undefined;
  mono: string | undefined;
} {
  const sans = cssFamily(fonts?.sans, SANS_FALLBACK);
  return {
    sans,
    heading: cssFamily(fonts?.heading, SANS_FALLBACK) ?? sans,
    mono: cssFamily(fonts?.mono, MONO_FALLBACK),
  };
}
