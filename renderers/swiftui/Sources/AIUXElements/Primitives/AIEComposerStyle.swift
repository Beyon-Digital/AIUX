import SwiftUI

/// The shape shared by Liquid Glass containers.
public enum AIEGlass {
    /// SPEC size for the glass composer, and for cards that sit with it.
    public static let radius: CGFloat = 24
}

/// How a composer is drawn.
///
/// Liquid Glass needs iOS or macOS 26 and a Swift 6.2 or later compiler.
/// Everywhere else every style is the bordered, solid composer.
///
///     AIEChatView(data: chat).aieComposerStyle(.solid)
public enum AIEComposerStyle: CaseIterable, Sendable {
    /// Glass for the composer of a chat or conversation; solid on its own.
    case automatic
    /// Glass wherever the system has it, including a composer on its own.
    case glass
    /// The bordered composer everywhere.
    case solid

    static var isGlassAvailable: Bool {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *) { return true }
        #endif
        return false
    }

    func usesGlass(inChat: Bool, available: Bool = AIEComposerStyle.isGlassAvailable) -> Bool {
        guard available else { return false }
        return switch self {
        case .automatic: inChat
        case .glass: true
        case .solid: false
        }
    }
}

private struct AIEComposerStyleKey: EnvironmentKey {
    static let defaultValue = AIEComposerStyle.automatic
}

private struct AIEComposerInChatKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    var aieComposerStyle: AIEComposerStyle {
        get { self[AIEComposerStyleKey.self] }
        set { self[AIEComposerStyleKey.self] = newValue }
    }
}

extension EnvironmentValues {
    /// Set on the footer of a composer dock.
    var aieComposerInChat: Bool {
        get { self[AIEComposerInChatKey.self] }
        set { self[AIEComposerInChatKey.self] = newValue }
    }
}

public extension View {
    /// Sets how composers in this view and its children are drawn.
    func aieComposerStyle(_ style: AIEComposerStyle) -> some View {
        environment(\.aieComposerStyle, style)
    }

    /// Pins `footer`, normally a composer, to the bottom of a conversation, above
    /// the safe area and the keyboard. Scrolling content stays clear of it at the
    /// end; with glass it scrolls underneath, otherwise the footer is opaque.
    ///
    ///     AIEMessageScroller(...) { ... }
    ///         .aieComposerDock { AIEPromptInputView(data: input) }
    func aieComposerDock<Footer: View>(@ViewBuilder footer: () -> Footer) -> some View {
        modifier(AIEComposerDock(footer: footer()))
    }

    /// Docks `footer` at the bottom with nothing painted behind it, so content
    /// passes underneath: for a footer that sits over chrome the host draws.
    func aieFloatingDock<Footer: View>(@ViewBuilder footer: () -> Footer) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            footer().environment(\.aieComposerInChat, true)
        }
    }
}

private struct AIEComposerDock<Footer: View>: ViewModifier {
    let footer: Footer

    @Environment(\.aieComposerStyle) private var style
    @AIEColors private var colors

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *), style.usesGlass(inChat: true) {
            // A bar gets the system's scroll edge effect under it; soft, so
            // no hard line cuts the conversation off above the composer.
            content
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .safeAreaBar(edge: .bottom, spacing: 0) {
                    footer.environment(\.aieComposerInChat, true)
                }
        } else {
            solid(content)
        }
        #else
        solid(content)
        #endif
    }

    private func solid(_ content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            footer
                .environment(\.aieComposerInChat, true)
                // Under the keyboard too, so rows never show around its corners.
                .background { colors.background.ignoresSafeArea() }
        }
    }
}
