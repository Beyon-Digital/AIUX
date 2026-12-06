import SwiftUI
#if canImport(AIUXElements)
import AIUXElements
#endif

// SwiftUI side of the element view. Kept apart from the Expo view so SwiftUI
// names never meet ExpoModulesCore ones.

/// Props as they arrive from JS, applied together after each update.
struct AIUXElementProps {
    var element = ""
    var propsJson = "{}"
    var themeJson: String?
    var fill = false
    /// "glass" or "solid" for a prompt input; anything else is automatic.
    var composerStyle: String?
    var attachKind: String?

    /// Chat scrolls its own content, so it never sizes to it.
    var fillsHost: Bool { fill || element == "chat" }

    var resolvedComposerStyle: AIEComposerStyle {
        switch composerStyle {
        case "glass": .glass
        case "solid": .solid
        default: .automatic
        }
    }

    var resolvedAttachKind: AIEPromptInputAttachKind {
        attachKind.flatMap(AIEPromptInputAttachKind.init(rawValue:)) ?? .files
    }
}

final class AIUXElementModel: ObservableObject {
    @Published var props = AIUXElementProps()
    @Published var theme = AIUXElementTheme(json: nil)
    var onEvent: (AIEEvent) -> Void = { _ in }
    var onSize: (CGSize) -> Void = { _ in }
}

struct AIUXElementRootView: View {
    @ObservedObject var model: AIUXElementModel

    var body: some View {
        sized
            .aieComposerStyle(model.props.resolvedComposerStyle)
            .aiePromptInputAttachKind(model.props.resolvedAttachKind)
            .aieTheme(model.theme.values)
            .transformEnvironment(\.colorScheme) { scheme in
                scheme = model.theme.forcedScheme ?? scheme
            }
            // Local state (open, draft) never carries over to another element.
            .id(model.props.element)
    }

    private var content: some View {
        AIUXElementContent(
            element: model.props.element,
            propsJson: model.props.propsJson,
            onEvent: { model.onEvent($0) }
        )
    }

    @ViewBuilder
    private var sized: some View {
        if model.props.fillsHost {
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else {
            // The stack keeps a measurable view when the element draws nothing.
            // `fixedSize` measures the ideal height whatever height the host has.
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(
                    for: CGSize.self,
                    of: { $0.size },
                    action: { model.onSize($0) }
                )
                // The host's height trails an animating element by a frame or two.
                // Without `minHeight` a taller element is centred, so it jumps.
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        }
    }
}
