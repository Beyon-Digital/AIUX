import ExpoModulesCore

/// Element-level Expo views (ADR 0009): one generic native view per element
/// instance, fed by JSON props and reporting JSON events. Independent of the
/// session module and the Rust core.
public class AIUXElementModule: Module {

    public func definition() -> ModuleDefinition {
        Name("AIUXElement")

        View(AIUXElementView.self) {
            Events("onElementEvent", "onContentSize")

            Prop("element") { (view: AIUXElementView, element: String) in
                view.pending.element = element
            }
            Prop("propsJson") { (view: AIUXElementView, propsJson: String) in
                view.pending.propsJson = propsJson
            }
            Prop("theme") { (view: AIUXElementView, theme: String?) in
                view.pending.themeJson = theme
            }
            Prop("sizing") { (view: AIUXElementView, sizing: String) in
                view.pending.fill = sizing == "fill"
            }
            Prop("composerStyle") { (view: AIUXElementView, style: String?) in
                view.pending.composerStyle = style
            }
            Prop("attachKind") { (view: AIUXElementView, kind: String?) in
                view.pending.attachKind = kind
            }

            OnViewDidUpdateProps { (view: AIUXElementView) in
                view.applyProps()
            }
        }
    }
}
