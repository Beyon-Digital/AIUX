package aiux.example

import aiux.compose.AIUX
import aiux.compose.AIUXThemeProvider
import aiux.compose.AIUXTheme
import aiux.compose.AIUXMotion
import aiux.compose.toAIEPalette
import aiux.example.demo.DemoScriptParser
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Chat
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Widgets
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import aiux.elements.theme.AIE
import aiux.elements.theme.AIEMotionSettings
import aiux.elements.theme.AIETheme
import aiux.gallery.galleryElements
import androidx.lifecycle.compose.collectAsStateWithLifecycle

class MainActivity : ComponentActivity() {
    private lateinit var controller: DemoController
    private val ui = DemoUiState()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val scenario = assets.open("demo/scenario.json").bufferedReader().use { it.readText() }
        controller = DemoController(DemoScriptParser.parse(scenario))
        open(intent)
        controller.restart(autoplay = intent.getBooleanExtra("autoplay", false))
        setContent {
            val dark = when (ui.theme) {
                ThemeMode.System -> isSystemInDarkTheme()
                ThemeMode.Light -> false
                ThemeMode.Dark -> true
            }
            LaunchedEffect(dark) {
                val bars = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { dark }
                enableEdgeToEdge(statusBarStyle = bars, navigationBarStyle = bars)
            }
            val base = if (dark) AIUXTheme.dark() else AIUXTheme.light()
            AIUXThemeProvider(theme = base.copy(motion = if (ui.motion) AIUXMotion.Full else AIUXMotion.Reduced)) {
                DemoApp(controller, ui, dark)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        open(intent)
        if (intent.getBooleanExtra("autoplay", false)) controller.restart(autoplay = true)
    }

    override fun onDestroy() {
        controller.close()
        super.onDestroy()
    }

    /** `--es tab live|elements` picks the tab. */
    private fun open(intent: Intent) {
        val key = intent.getStringExtra("tab") ?: return
        DemoTab.entries.firstOrNull { it.key == key }?.let { ui.tab = it }
    }
}

/** Top-level destinations, shown in the bottom navigation. */
enum class DemoTab(val key: String, val label: String, val icon: ImageVector) {
    Live("live", "Live", Icons.AutoMirrored.Filled.Chat),
    Elements("elements", "Elements", Icons.Filled.Widgets),
}

enum class ThemeMode(val label: String) { System("System"), Light("Light"), Dark("Dark") }

/** Screen state for the demo. Held by the activity; survives configuration changes. */
class DemoUiState {
    var tab by mutableStateOf(DemoTab.Live)
    var elementId by mutableStateOf<String?>(null)
    var fixture by mutableStateOf<String?>(null)
    var showFixturePicker by mutableStateOf(false)
    var theme by mutableStateOf(ThemeMode.System)
    var motion by mutableStateOf(true)
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun DemoApp(controller: DemoController, ui: DemoUiState, dark: Boolean) {
    ui.fixture?.let { name ->
        BackHandler { ui.fixture = null }
        FixtureScreen(name = name, onBack = { ui.fixture = null })
        return
    }
    val element = ui.elementId?.let { id -> galleryElements.firstOrNull { it.id == id } }
    BackHandler(enabled = ui.tab == DemoTab.Elements && element != null) { ui.elementId = null }

    Scaffold(
        topBar = {
            val title = when {
                ui.tab == DemoTab.Live -> DemoTab.Live.label
                element != null -> element.title
                else -> DemoTab.Elements.label
            }
            // Material's default container tints lavender; the palette keeps the bars neutral.
            TopAppBar(
                title = { Text(title, style = MaterialTheme.typography.titleMedium) },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = AIE.colors.background,
                    scrolledContainerColor = AIE.colors.background,
                    titleContentColor = AIE.colors.foreground,
                    navigationIconContentColor = AIE.colors.foreground,
                    actionIconContentColor = AIE.colors.foreground,
                ),
                navigationIcon = {
                    if (ui.tab == DemoTab.Elements && element != null) {
                        IconButton(onClick = { ui.elementId = null }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back to elements")
                        }
                    }
                },
                actions = {
                    if (ui.tab == DemoTab.Live) {
                        IconButton(onClick = { controller.restart() }) {
                            Icon(Icons.Filled.Refresh, contentDescription = "Restart demo")
                        }
                    }
                    IconButton(onClick = { ui.showFixturePicker = true }) {
                        Icon(Icons.AutoMirrored.Filled.MenuBook, contentDescription = "Open fixture catalog")
                    }
                    SettingsMenu(ui)
                },
            )
        },
        bottomBar = {
            NavigationBar(containerColor = AIE.colors.background) {
                DemoTab.entries.forEach { tab ->
                    NavigationBarItem(
                        selected = ui.tab == tab,
                        onClick = { ui.tab = tab },
                        icon = { Icon(tab.icon, contentDescription = null) },
                        label = { Text(tab.label) },
                        colors = NavigationBarItemDefaults.colors(
                            indicatorColor = AIE.colors.muted,
                            selectedIconColor = AIE.colors.foreground,
                            selectedTextColor = AIE.colors.foreground,
                            unselectedIconColor = AIE.colors.mutedForeground,
                            unselectedTextColor = AIE.colors.mutedForeground,
                        ),
                    )
                }
            }
        },
    ) { padding ->
        when (ui.tab) {
            DemoTab.Live -> LiveScreen(controller, Modifier.padding(padding))
            DemoTab.Elements -> ElementsTab(ui, dark, Modifier.padding(padding))
        }
    }

    if (ui.showFixturePicker) {
        FixturePickerSheet(
            onPick = {
                ui.showFixturePicker = false
                ui.fixture = it
            },
            onDismiss = { ui.showFixturePicker = false },
        )
    }
}

/** Appearance and motion. Labels are the choices themselves; the selected one has a check. */
@Composable
private fun SettingsMenu(ui: DemoUiState) {
    var expanded by remember { mutableStateOf(false) }
    IconButton(onClick = { expanded = true }) {
        Icon(Icons.Filled.Settings, contentDescription = "Display settings")
    }
    DropdownMenu(
        expanded = expanded,
        onDismissRequest = { expanded = false },
        containerColor = AIE.colors.card,
    ) {
        SectionLabel("Appearance")
        ThemeMode.entries.forEach { mode ->
            val selected = ui.theme == mode
            DropdownMenuItem(
                text = { Text(mode.label) },
                trailingIcon = { if (selected) Icon(Icons.Filled.Check, contentDescription = null) },
                onClick = {
                    ui.theme = mode
                    expanded = false
                },
                modifier = Modifier.semantics { this.selected = selected },
            )
        }
        HorizontalDivider()
        SectionLabel("Motion")
        listOf(true to "On", false to "Off").forEach { (on, label) ->
            val selected = ui.motion == on
            DropdownMenuItem(
                text = { Text(label) },
                trailingIcon = { if (selected) Icon(Icons.Filled.Check, contentDescription = null) },
                onClick = {
                    ui.motion = on
                    expanded = false
                },
                modifier = Modifier.semantics { this.selected = selected },
            )
        }
    }
}

@Composable
private fun SectionLabel(text: String) {
    Text(
        text,
        modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp),
        color = AIE.colors.mutedForeground,
        style = MaterialTheme.typography.labelMedium,
    )
}

/** Element screens: the renderer palette, with the motion setting applied to the elements. */
@Composable
private fun ElementsTab(ui: DemoUiState, dark: Boolean, modifier: Modifier) {
    val palette = AIUX.theme.toAIEPalette()
    AIETheme(
        light = palette,
        dark = palette,
        darkTheme = dark,
        motion = if (ui.motion) AIEMotionSettings.Default else AIEMotionSettings.None,
    ) {
        ElementsScreen(
            elementId = ui.elementId,
            onOpen = { ui.elementId = it },
            modifier = modifier,
        )
    }
}
