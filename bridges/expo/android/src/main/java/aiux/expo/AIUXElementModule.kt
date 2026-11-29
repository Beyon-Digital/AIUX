package aiux.expo

import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

/**
 * Element-level Expo views (ADR 0009): one generic native view per element
 * instance, fed by JSON props and reporting JSON events. Independent of the
 * session module and the Rust core.
 */
class AIUXElementModule : Module() {

    override fun definition() = ModuleDefinition {
        Name("AIUXElement")

        View(AIUXElementView::class) {
            Events("onElementEvent", "onContentSize")

            Prop("element") { view: AIUXElementView, element: String ->
                view.elementId = element
            }
            Prop("propsJson") { view: AIUXElementView, propsJson: String ->
                view.propsJson = propsJson
            }
            Prop("theme") { view: AIUXElementView, theme: String? ->
                view.themeJson = theme
            }
            Prop("sizing") { view: AIUXElementView, sizing: String ->
                view.fill = sizing == "fill"
            }

            OnViewDestroys { view: AIUXElementView ->
                view.dispose()
            }
        }
    }
}
