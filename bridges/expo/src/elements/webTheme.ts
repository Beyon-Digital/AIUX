import { cssFonts } from "../fonts.js";
import type { AIUXColorRole, AIUXColorRoles, AIUXThemeInput } from "../types.js";
import { DARK_TOKEN_VARS, LIGHT_TOKEN_VARS } from "./schemeTokens.js";

/**
 * AIUX theme roles → the shadcn variables the web elements read. Matches the
 * native element views: AIUX `accent` is shadcn `primary`, and shadcn
 * `accent` is the hover fill.
 */
const ROLE_VARS: readonly (readonly [AIUXColorRole, readonly string[]])[] = [
  ["background", ["--background"]],
  [
    "foreground",
    [
      "--foreground",
      "--card-foreground",
      "--popover-foreground",
      "--secondary-foreground",
      "--accent-foreground",
    ],
  ],
  ["surface", ["--secondary", "--muted", "--accent"]],
  ["surfaceElevated", ["--card", "--popover"]],
  ["accent", ["--primary", "--ring"]],
  ["accentForeground", ["--primary-foreground"]],
  ["muted", ["--muted-foreground"]],
  // After `muted`, so the explicit text role wins.
  ["mutedForeground", ["--muted-foreground"]],
  ["destructive", ["--destructive"]],
  ["success", ["--success"]],
  ["warning", ["--warning"]],
  ["border", ["--border", "--input"]],
];

export interface WebElementTheme {
  /** Class that forces the scheme; absent when the system decides. */
  className: "light" | "dark" | undefined;
  vars: Record<string, string>;
}

function parseInput(
  theme: AIUXThemeInput | string | undefined,
): AIUXThemeInput | undefined {
  if (typeof theme !== "string") return theme;
  try {
    const parsed: unknown = JSON.parse(theme);
    return typeof parsed === "object" && parsed !== null
      ? (parsed as AIUXThemeInput)
      : undefined;
  } catch {
    return undefined;
  }
}

export function resolveWebTheme(
  theme: AIUXThemeInput | string | undefined,
  systemDark: boolean,
): WebElementTheme {
  const input = parseInput(theme);
  const forced =
    input?.colorScheme === "light" || input?.colorScheme === "dark"
      ? input.colorScheme
      : undefined;
  const scheme = forced ?? (systemDark ? "dark" : "light");
  const vars: Record<string, string> =
    forced === undefined
      ? {}
      : { ...(forced === "dark" ? DARK_TOKEN_VARS : LIGHT_TOKEN_VARS) };

  const colors = input?.colors;
  if (colors) {
    const palette: AIUXColorRoles | undefined =
      "light" in colors || "dark" in colors
        ? (colors as { light?: AIUXColorRoles; dark?: AIUXColorRoles })[scheme]
        : (colors as AIUXColorRoles);
    for (const [role, names] of ROLE_VARS) {
      const value = palette?.[role];
      if (value === undefined) continue;
      for (const name of names) vars[name] = value;
    }
  }
  const fonts = cssFonts(input?.fonts);
  if (fonts.sans) vars["--font-sans"] = fonts.sans;
  if (fonts.mono) vars["--font-mono"] = fonts.mono;
  return { className: forced, vars };
}
