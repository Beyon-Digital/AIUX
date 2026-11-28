package aiux.expo

import aiux.elements.theme.AIEPalette
import androidx.compose.ui.graphics.Color
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * `AIUXThemeInput` JSON → element palettes. Element views apply `colors` and
 * `colorScheme`; roles missing from the payload keep the generated tokens.
 */
internal class AIUXElementTheme(
    val dark: Boolean,
    val light: AIEPalette,
    val darkPalette: AIEPalette,
) {
    companion object {
        fun parse(themeJson: String?, systemDark: Boolean): AIUXElementTheme {
            val root = themeJson?.let {
                runCatching { Json.parseToJsonElement(it) as? JsonObject }.getOrNull()
            }
            val dark = when (root?.string("colorScheme")) {
                "light" -> false
                "dark" -> true
                else -> systemDark
            }
            val colors = root?.get("colors") as? JsonObject
            val scoped = colors?.get("light") is JsonObject || colors?.get("dark") is JsonObject
            return AIUXElementTheme(
                dark = dark,
                light = apply(AIEPalette.Light, if (scoped) colors?.get("light") else colors),
                darkPalette = apply(AIEPalette.Dark, if (scoped) colors?.get("dark") else colors),
            )
        }

        /**
         * Same mapping as the web and iOS element views: AIUX `accent` is the
         * element `primary`, and the element `accent` is the hover fill.
         */
        private fun apply(base: AIEPalette, source: JsonElement?): AIEPalette {
            val roles = source as? JsonObject ?: return base
            fun color(role: String): Color? =
                roles.string(role)?.let(AIUXThemeJson::parseColor)

            val foreground = color("foreground")
            val surface = color("surface")
            val elevated = color("surfaceElevated")
            val accent = color("accent")
            val border = color("border")
            return base.copy(
                background = color("background") ?: base.background,
                foreground = foreground ?: base.foreground,
                card = elevated ?: base.card,
                cardForeground = foreground ?: base.cardForeground,
                popover = elevated ?: base.popover,
                popoverForeground = foreground ?: base.popoverForeground,
                primary = accent ?: base.primary,
                primaryForeground = color("accentForeground") ?: base.primaryForeground,
                secondary = surface ?: base.secondary,
                secondaryForeground = foreground ?: base.secondaryForeground,
                muted = surface ?: base.muted,
                mutedForeground = color("mutedForeground") ?: color("muted") ?: base.mutedForeground,
                accent = surface ?: base.accent,
                accentForeground = foreground ?: base.accentForeground,
                destructive = color("destructive") ?: base.destructive,
                success = color("success") ?: base.success,
                warning = color("warning") ?: base.warning,
                border = border ?: base.border,
                input = border ?: base.input,
                ring = accent ?: base.ring,
            )
        }

        private fun JsonObject.string(key: String): String? =
            (this[key] as? JsonPrimitive)?.contentOrNull
    }
}
