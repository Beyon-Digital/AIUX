/** `AIUXThemeInput` (the native theme roles) → the web renderer's theme. */
import type { AiuxTheme, AiuxThemeColors } from "@beyond-digital/aiux-web";

import { cssFonts } from "./fonts";
import type { AIUXColorRole, AIUXColorRoles, AIUXThemeInput } from "./types";

/** Web renderer colour → native role. Native `muted` is a fill, not text. */
const COLOR_ROLES: readonly (readonly [keyof AiuxThemeColors, AIUXColorRole])[] =
  [
    ["background", "background"],
    ["foreground", "foreground"],
    ["surface", "surface"],
    ["surfaceElevated", "surfaceElevated"],
    ["userSurface", "userSurface"],
    ["assistantSurface", "assistantSurface"],
    ["accent", "accent"],
    ["accentForeground", "accentForeground"],
    ["muted", "mutedForeground"],
    ["border", "border"],
    ["destructive", "destructive"],
    ["success", "success"],
    ["warning", "warning"],
  ];

function parse(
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

function px(
  values: Partial<Record<string, number>> | undefined,
): Record<string, string> {
  return Object.fromEntries(
    Object.entries(values ?? {}).map(([key, value]) => [key, `${value}px`]),
  );
}

export function toWebTheme(
  theme: AIUXThemeInput | string | undefined,
  systemDark: boolean,
): AiuxTheme {
  const input = parse(theme);
  const scheme =
    input?.colorScheme === "light" || input?.colorScheme === "dark"
      ? input.colorScheme
      : systemDark
        ? "dark"
        : "light";

  const source = input?.colors;
  const palette: AIUXColorRoles | undefined =
    source && ("light" in source || "dark" in source)
      ? (source as { light?: AIUXColorRoles; dark?: AIUXColorRoles })[scheme]
      : (source as AIUXColorRoles | undefined);
  const colors: Partial<AiuxThemeColors> = {};
  for (const [name, role] of COLOR_ROLES) {
    const value = palette?.[role];
    if (value !== undefined) colors[name] = value;
  }

  const motion = input?.motion;
  const fonts = cssFonts(input?.fonts);
  const roles = {
    body: fonts.sans,
    caption: fonts.sans,
    label: fonts.sans,
    heading: fonts.heading,
    title: fonts.heading,
    code: fonts.mono,
  };
  const typography = Object.fromEntries(
    Object.entries(roles)
      .filter(([, family]) => family !== undefined)
      .map(([role, family]) => [role, { fontFamily: family as string }]),
  );
  return {
    colorScheme: scheme,
    colors,
    ...(Object.keys(typography).length ? { typography } : {}),
    spacing: px(input?.spacing),
    radius: px(input?.radius),
    ...(motion === "reduced"
      ? { motion: { reduce: true, durationMs: 0 } }
      : motion?.duration !== undefined
        ? { motion: { durationMs: motion.duration * 1000 } }
        : {}),
    ...(input?.density
      ? { density: input.density === "compact" ? "compact" : "comfortable" }
      : {}),
  };
}
