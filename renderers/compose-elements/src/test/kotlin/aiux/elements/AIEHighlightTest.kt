package aiux.elements

import aiux.elements.code.AIEAnsiColor
import aiux.elements.code.AIEToken
import aiux.elements.code.AIETokenKind
import aiux.elements.code.aieHighlight
import aiux.elements.foundation.AIEJson
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class AIEHighlightTest {

    private val languages = listOf(
        "bash", "css", "diff", "html", "javascript", "json", "jsx", "markdown", "python", "sql", "tsx",
        "typescript", "yaml", "kotlin", "swift", "rust", "ansi", "unknown",
    )

    private fun cases(): List<JsonObject> {
        var dir: File? = File(System.getProperty("user.dir")).absoluteFile
        while (dir != null && !File(dir, "design/fixtures/highlight").isDirectory) dir = dir.parentFile
        val files = File(checkNotNull(dir) { "design/fixtures/highlight not found" }, "design/fixtures/highlight")
            .listFiles { f -> f.extension == "json" }.orEmpty().sortedBy { it.name }
        return files.flatMap { file -> AIEJson.parseToJsonElement(file.readText()).jsonArray.map { it.jsonObject } }
    }

    private fun JsonObject.string(key: String) = getValue(key).jsonPrimitive.content

    private fun token(json: JsonObject) = AIEToken(
        text = json.string("text"),
        kind = AIETokenKind.entries.first { it.name.equals(json.string("kind"), ignoreCase = true) },
        ansi = json["ansi"]?.jsonPrimitive?.content
            ?.let { name -> AIEAnsiColor.entries.first { it.name.equals(name, ignoreCase = true) } },
        bold = json["bold"]?.jsonPrimitive?.content == "true",
    )

    private fun joined(lines: List<List<AIEToken>>) =
        lines.joinToString("\n") { line -> line.joinToString("") { it.text } }

    @Test
    fun matchesEveryFixture() {
        val cases = cases()
        assertTrue(cases.size >= languages.size)
        for (case in cases) {
            val expected = case.getValue("tokens").jsonArray
                .map { line -> line.jsonArray.map { token(it.jsonObject) } }
            val actual = aieHighlight(case.string("code"), case.string("language"))
            assertEquals(expected, actual, "${case.string("language")}: ${case.string("name")}")
        }
    }

    @Test
    fun everyTruncationKeepsTheText() {
        for (case in cases()) {
            val code = case.string("code")
            for (language in languages) {
                for (end in 0..code.length) {
                    val prefix = code.substring(0, end)
                    val lines = aieHighlight(prefix, language)
                    if (language != "ansi") assertEquals(prefix.replace("\r\n", "\n"), joined(lines), language)
                }
            }
        }
    }

    @Test
    fun aliasesMatchFullNames() {
        val code = "const a = \"b\" # c\nfn x() {}"
        val aliases = mapOf(
            "ts" to "typescript", "js" to "javascript", "sh" to "bash", "yml" to "yaml",
            "kt" to "kotlin", "py" to "python", "rs" to "rust", "TSX" to "tsx",
        )
        for ((alias, name) in aliases) assertEquals(aieHighlight(code, name), aieHighlight(code, alias), alias)
        assertEquals(listOf(listOf(AIEToken("x y", AIETokenKind.Plain))), aieHighlight("x y", null))
    }

    @Test
    fun linesAreNormalised() {
        val plain = AIETokenKind.Plain
        assertEquals(
            listOf(listOf(AIEToken("a", plain)), emptyList(), emptyList()),
            aieHighlight("a\r\n\r\n", null),
        )
    }

    /** Repeated unmatched openers would take minutes with a quadratic scan. */
    @Test
    fun hostileInputStaysLinear() {
        val pieces = listOf(
            "\"", "'", "`", "/*", "(/[", "= /[", "[", "[[](", "**", "<", "<a ", "<!--", "<script>", "&", "\${",
            "<<A\n", "#", "##\"", "r#", "r#\"", "{", ":", "- |\n", "\u001b[", "\u001b]", "$", "\\", "<T ",
        )
        val started = System.nanoTime()
        for (language in languages) {
            for (piece in pieces) aieHighlight(piece.repeat(60_000 / piece.length), language)
        }
        val seconds = (System.nanoTime() - started) / 1_000_000_000
        assertTrue(seconds < 60, "took ${seconds}s")
    }
}
