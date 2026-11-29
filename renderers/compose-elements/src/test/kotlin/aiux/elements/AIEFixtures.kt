package aiux.elements

import aiux.elements.foundation.AIEJson
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File

/** Element fixtures from design/fixtures/elements, shared by all three renderers. */
object AIEFixtures {
    /**
     * Case name to decoded data, in file order. Fails loudly on a missing file or a repeated name.
     * `AIEFixtures.load("tool", AIEToolData.serializer())`
     */
    fun <T> load(id: String, serializer: KSerializer<T>): Map<String, T> {
        val root = AIEJson.parseToJsonElement(File(directory(), "$id.json").readText())
        val cases = root.jsonObject.getValue("cases").jsonArray.map { it.jsonObject }
        val loaded = cases.associate { case ->
            case.getValue("name").jsonPrimitive.content to
                AIEJson.decodeFromJsonElement(serializer, case.getValue("data"))
        }
        check(loaded.isNotEmpty() && loaded.size == cases.size) { "$id.json needs uniquely named cases" }
        return loaded
    }

    /** Walks up from the module directory to the repo root. */
    private fun directory(): File =
        generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .map { File(it, "design/fixtures/elements") }
            .firstOrNull { it.isDirectory }
            ?: error("design/fixtures/elements not found")
}
