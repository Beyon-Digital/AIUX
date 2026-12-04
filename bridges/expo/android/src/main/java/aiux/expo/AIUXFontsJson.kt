package aiux.expo

import aiux.elements.theme.AIEFonts
import android.content.Context
import android.graphics.Typeface
import androidx.compose.ui.text.font.AndroidFont
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontLoadingStrategy
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import com.facebook.react.common.assets.ReactFontManager
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/** A face React Native already holds, such as one `expo-font` registered. */
private class AIUXHostFont(val typeface: Typeface, override val weight: FontWeight) :
    AndroidFont(FontLoadingStrategy.Blocking, AIUXHostFontLoader, FontVariation.Settings()) {
    override val style: FontStyle = FontStyle.Normal
}

private object AIUXHostFontLoader : AndroidFont.TypefaceLoader {
    override fun loadBlocking(context: Context, font: AndroidFont): Typeface = (font as AIUXHostFont).typeface
    override suspend fun awaitLoad(context: Context, font: AndroidFont): Typeface = loadBlocking(context, font)
}

/** `AIUXThemeInput.fonts` → element fonts. */
internal object AIUXFontsJson {

    fun parse(themeJson: String?, context: Context): AIEFonts {
        val root = themeJson?.let { runCatching { Json.parseToJsonElement(it) as? JsonObject }.getOrNull() }
        val fonts = root?.get("fonts") as? JsonObject ?: return AIEFonts()
        return AIEFonts(
            sans = family(fonts["sans"], context),
            heading = family(fonts["heading"], context),
            mono = family(fonts["mono"], context),
        )
    }

    /** One name, or a file per weight; Compose synthesizes the weights not listed. */
    private fun family(element: JsonElement?, context: Context): FontFamily? {
        val files: List<Pair<FontWeight, String>> = when (element) {
            is JsonPrimitive -> listOfNotNull(element.contentOrNull?.let { FontWeight.Normal to it })
            is JsonObject -> listOf(
                FontWeight.Normal to "regular",
                FontWeight.Medium to "medium",
                FontWeight.SemiBold to "semibold",
                FontWeight.Bold to "bold",
            ).mapNotNull { (weight, key) -> (element[key] as? JsonPrimitive)?.contentOrNull?.let { weight to it } }
            else -> emptyList()
        }
        val faces = files.filter { it.second.isNotBlank() }.map { (weight, name) ->
            AIUXHostFont(ReactFontManager.getInstance().getTypeface(name, Typeface.NORMAL, context.assets), weight)
        }
        return if (faces.isEmpty()) null else FontFamily(faces)
    }
}
