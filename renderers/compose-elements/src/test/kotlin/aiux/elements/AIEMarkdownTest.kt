package aiux.elements

import aiux.elements.foundation.AIEJson
import aiux.elements.markdown.MdAlign
import aiux.elements.markdown.MdBlock
import aiux.elements.markdown.MdRun
import aiux.elements.markdown.aieCloseMarkdown
import aiux.elements.markdown.aieParseMarkdown
import aiux.elements.markdown.aieSafeUrl
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class AIEMarkdownTest {

    private fun cases(name: String): List<JsonObject> {
        var dir: File? = File(System.getProperty("user.dir")).absoluteFile
        while (dir != null && !File(dir, "design/fixtures/markdown").isDirectory) dir = dir.parentFile
        val file = File(checkNotNull(dir) { "design/fixtures/markdown not found" }, "design/fixtures/markdown/$name")
        return AIEJson.parseToJsonElement(file.readText()).jsonArray.map { it.jsonObject }
    }

    private fun JsonObject.string(key: String) = getValue(key).jsonPrimitive.content

    private inline fun <reified T : MdBlock> only(source: String): T {
        val blocks = aieParseMarkdown(source)
        assertEquals(1, blocks.size, blocks.toString())
        return assertIs<T>(blocks.single())
    }

    private fun runs(source: String) = only<MdBlock.Paragraph>(source).runs

    private fun List<MdRun>.plain() = joinToString("") { it.text }

    private fun List<MdRun>.links() = mapNotNull { it.link?.url }

    @Test
    fun closesStreamingFixtures() {
        for (case in cases("streaming.json")) {
            val input = case.string("input")
            assertEquals(case.string("closed"), aieCloseMarkdown(input), "input: $input")
        }
    }

    @Test
    fun onlyAllowedSchemesAreTappable() {
        for (case in cases("links.json")) {
            val url = case.string("url")
            assertEquals(case.string("tappable") == "true", aieSafeUrl(url) != null, url)
        }
    }

    @Test
    fun unsafeLinksKeepTheirLabelOnly() {
        val result = runs("[a](javascript:alert(1)) ![b](data:image/png;base64,AA==) [c](/d)")
        assertEquals("a b c", result.plain())
        assertTrue(result.links().isEmpty())
        assertNull(runs("[x](&#106;avascript:alert(1))").single().link)
    }

    @Test
    fun remoteImagesBecomeAltTextLinks() {
        val result = runs("![b](http://x.dev/i.png) ![](https://x.dev/j.png) ![c][ref]\n\n[ref]: https://x.dev/k.png")
        assertEquals("b Image c", result.plain())
        assertEquals(
            listOf("http://x.dev/i.png", "https://x.dev/j.png", "https://x.dev/k.png"),
            result.links(),
        )
    }

    @Test
    fun readsInlineStyles() {
        val result = runs("**b** *i* ~~s~~ `a*b` ***bi***")
        assertTrue(result.first { it.text == "b" }.bold)
        assertTrue(result.first { it.text == "i" }.italic)
        assertTrue(result.first { it.text == "s" }.strike)
        assertTrue(result.first { it.text == "a*b" }.code)
        assertTrue(result.first { it.text == "bi" }.let { it.bold && it.italic })
        assertEquals("b i s a*b bi", result.plain())
    }

    @Test
    fun resolvesLinks() {
        val source = "[l](https://a.dev \"t\") <http://b.dev> www.c.dev <d@e.dev> [ref][r], [r], [none]\n\n[r]: https://r.dev"
        val result = runs(source)
        assertEquals(
            listOf(
                "https://a.dev", "http://b.dev", "https://www.c.dev", "mailto:d@e.dev",
                "https://r.dev", "https://r.dev",
            ),
            result.links(),
        )
        assertEquals("l http://b.dev www.c.dev d@e.dev ref, r, [none]", result.plain())
    }

    @Test
    fun marksCitations() {
        val result = runs("Fact [1](aiux-cite:s1)[2](aiux-cite:s2).")
        assertEquals(listOf("s1", "s2"), result.mapNotNull { it.link?.citation })
        assertEquals("Fact 12.", result.plain())
    }

    @Test
    fun decodesEscapesEntitiesBreaksAndHtml() {
        assertEquals("* & < A [x]", runs("\\* &amp; &lt; &#65; \\[x]").plain())
        assertEquals("a\nb c\nd", runs("a  \nb\nc<br/>d").plain())
        assertEquals("List<String> `", runs("List<String> \\`").plain())
        assertEquals("<div>x</div>", runs("<div>x</div>").plain())
    }

    @Test
    fun readsHeadingsAndRules() {
        val blocks = aieParseMarkdown("# One #\n\nTwo\n---\n\n***\n\n###### Six")
        assertEquals(listOf(1, 2, 6), blocks.filterIsInstance<MdBlock.Heading>().map { it.level })
        assertEquals(listOf("One", "Two", "Six"), blocks.filterIsInstance<MdBlock.Heading>().map { it.runs.plain() })
        assertEquals(MdBlock.Rule, blocks[2])
    }

    @Test
    fun readsListsAndTasks() {
        val ordered = only<MdBlock.Items>("3. a\n4. b")
        assertTrue(ordered.ordered)
        assertEquals(3, ordered.start)
        val tasks = only<MdBlock.Items>("- [x] done\n- [ ] todo\n  - nested\n- plain")
        assertEquals(listOf(true, false, null), tasks.items.map { it.checked })
        assertIs<MdBlock.Items>(tasks.items[1].blocks[1])
    }

    @Test
    fun readsQuotes() {
        val quote = only<MdBlock.Quote>("> a *b\n> c*\n>\n> - d")
        assertEquals("a b c", assertIs<MdBlock.Paragraph>(quote.blocks[0]).runs.plain())
        assertIs<MdBlock.Items>(quote.blocks[1])
    }

    @Test
    fun readsTables() {
        val table = only<MdBlock.Table>("| a |  | c |\n|:--|:-:|--:|\n| 1 | `x\\|y` |")
        assertEquals(listOf("a", "", "c"), table.header.map { it.plain() })
        assertEquals(listOf("1", "x|y", ""), table.rows.single().map { it.plain() })
        assertEquals(listOf(MdAlign.Start, MdAlign.Center, MdAlign.End), table.alignments)
    }

    @Test
    fun readsCode() {
        assertEquals(MdBlock.Code("const a\n\n  b", "ts"), only<MdBlock.Code>("```ts title\nconst a\n\n  b\n```"))
        assertEquals(MdBlock.Code("a\n  b", null), only<MdBlock.Code>("    a\n      b"))
        assertEquals(MdBlock.Code("open", "py"), only<MdBlock.Code>("```py\nopen"))
        val quoted = only<MdBlock.Quote>("> ```\n>   x\n> ```")
        assertEquals(MdBlock.Code("  x", null), quoted.blocks.single())
    }

    @Test
    fun streamingNeverShowsRawMarkers() {
        val source = "## A **title**\n\nSome **bold**, *italic*, ~~gone~~, `code` and " +
            "[a link](https://a.dev/path) with a note[1](aiux-cite:s1).\n\n- [x] first **item**\n- second\n\n" +
            "> quoted *text*\n\n| Name | Value |\n|------|------:|\n| **a** | `1` |\n\n```js\nconst a = '**';\n```\n\nEnd."
        val raw = listOf("**", "~~", "`", "](", "[", "|", "#", "aiux-cite")

        fun check(blocks: List<MdBlock>, prefix: String) {
            fun text(runs: List<MdRun>) {
                val shown = runs.filterNot { it.code }.plain()
                for (marker in raw) assertFalse(marker in shown, "$marker shown for: $prefix")
            }
            for (block in blocks) {
                when (block) {
                    is MdBlock.Paragraph -> text(block.runs)
                    is MdBlock.Heading -> text(block.runs)
                    is MdBlock.Quote -> check(block.blocks, prefix)
                    is MdBlock.Items -> block.items.forEach { check(it.blocks, prefix) }
                    is MdBlock.Table -> (listOf(block.header) + block.rows).forEach { row -> row.forEach(::text) }
                    is MdBlock.Code -> assertFalse("```" in block.code, "fence shown for: $prefix")
                    MdBlock.Rule -> Unit
                }
            }
        }
        for (end in 0..source.length) {
            val prefix = source.substring(0, end)
            check(aieParseMarkdown(aieCloseMarkdown(prefix)), prefix)
        }
    }

    @Test
    fun hostileInputDoesNotThrow() {
        val pieces = listOf("[", "](", "![", "*a ", "_a ", "*a _b ~~c ", "b* ", "`", ">", "- ", "-", "(", "|", "\\")
        val started = System.nanoTime()
        for (piece in pieces) {
            val source = piece.repeat(20_000 / piece.length)
            aieParseMarkdown(aieCloseMarkdown(source))
        }
        val seconds = (System.nanoTime() - started) / 1_000_000_000
        assertTrue(seconds < 60, "took ${seconds}s")
    }
}
