package aiux.elements

import aiux.elements.elements.AIEFileNode
import aiux.elements.elements.aieFileFolderOpen
import aiux.elements.elements.aieFileSelectEvent
import aiux.elements.elements.aieFileTree
import aiux.elements.foundation.AIEEvent
import aiux.elements.model.AIEFileEntryKind
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEFileTreeEntryData
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class AIEFileTreeTest {

    private val cases = AIEFixtures.load("file-tree", AIEFileTreeData.serializer())

    /** Every path in display order when all folders are open: a folder, then its children. */
    private fun visible(nodes: List<AIEFileNode>): List<String> =
        nodes.flatMap { listOf(it.path) + visible(it.children) }

    private fun tree(name: String) = aieFileTree(cases.getValue(name).entries)

    @Test
    fun expectationsCoverEveryFixtureCase() {
        assertEquals(setOf("default", "collapsed by default", "missing parent folders", "empty"), cases.keys)
    }

    @Test
    fun defaultTreeSortsFoldersFirstThenByName() {
        assertEquals(
            listOf(
                "docs", "docs/ux-notes.md",
                "src", "src/components", "src/components/Button.test.tsx", "src/components/Button.tsx",
                "src/lib", "src/lib/format-date.ts",
                "src/index.ts",
                "package.json", "README.md",
            ),
            visible(tree("default")),
        )
    }

    @Test
    fun missingParentFoldersAreCreatedAndFolderKindsWin() {
        assertEquals(
            listOf(
                "docs", "docs/café-notes.md",
                "src", "src/api", "src/api/errors", "src/api/errors/retry.ts", "src/api/client.ts",
                "src/data", "src/data/données", "src/data/données/utilisateurs.ts",
            ),
            visible(tree("missing parent folders")),
        )
        assertTrue(tree("missing parent folders").first { it.name == "docs" }.kind == AIEFileEntryKind.FOLDER)
    }

    @Test
    fun aFileThatIsAParentBecomesAFolder() {
        val nodes = aieFileTree(
            listOf(
                AIEFileTreeEntryData("src/x", AIEFileEntryKind.FILE),
                AIEFileTreeEntryData("src/x/y.ts", AIEFileEntryKind.FILE),
            ),
        )
        val x = nodes.single().children.single()
        assertEquals(AIEFileEntryKind.FOLDER, x.kind)
        assertEquals(listOf("src/x/y.ts"), x.children.map { it.path })
    }

    @Test
    fun pathsAreNormalisedBeforeBuilding() {
        val nodes = aieFileTree(listOf(AIEFileTreeEntryData("/src//a.ts", AIEFileEntryKind.FILE)))
        assertEquals(listOf("src", "src/a.ts"), visible(nodes))
    }

    @Test
    fun emptyEntriesMakeAnEmptyTree() {
        assertTrue(tree("empty").isEmpty())
    }

    @Test
    fun defaultExpansionOpensEveryFolderUnlessAListIsGiven() {
        assertTrue(aieFileFolderOpen("src/lib", emptyMap(), null))
        assertTrue(aieFileFolderOpen("src/components", emptyMap(), listOf("src", "src/components")))
        assertFalse(aieFileFolderOpen("src/lib", emptyMap(), listOf("src", "src/components")))
        assertFalse(aieFileFolderOpen("src", emptyMap(), emptyList()))
    }

    @Test
    fun aReaderToggleWinsOverTheDefault() {
        assertFalse(aieFileFolderOpen("src", mapOf("src" to false), null))
        assertTrue(aieFileFolderOpen("docs", mapOf("docs" to true), listOf("src")))
    }

    @Test
    fun selectingAFileEmitsItsPath() {
        assertEquals(
            AIEEvent.of("aiux.file.select", "path" to "src/index.ts"),
            aieFileSelectEvent("src/index.ts"),
        )
    }
}
