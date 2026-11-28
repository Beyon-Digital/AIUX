import SwiftUI

/// `open = userChoice ?? automatic`. Once the reader toggles, their choice wins.
/// `@State private var open = AIEOpenState()`, then set `open.automatic` from data.
public struct AIEOpenState: Equatable, Sendable {
    public var automatic: Bool
    public private(set) var userChoice: Bool?

    public init(automatic: Bool = false, userChoice: Bool? = nil) {
        self.automatic = automatic
        self.userChoice = userChoice
    }

    /// Reading resolves the rule above. Writing records the reader's choice.
    public var isOpen: Bool {
        get { userChoice ?? automatic }
        set { userChoice = newValue }
    }

    public mutating func toggle() { isOpen.toggle() }
}

/// A trigger button above content that fades in. Height changes are never animated.
///
///     AIECollapsible(isOpen: $isOpen) { Text("Details") } content: { Text("More") }
public struct AIECollapsible<Trigger: View, Content: View>: View {
    @Binding private var isOpen: Bool
    private let keepMounted: Bool
    private let trigger: Trigger
    private let content: Content

    /// `keepMounted` keeps closed content alive, so its local state survives.
    public init(
        isOpen: Binding<Bool>,
        keepMounted: Bool = false,
        @ViewBuilder trigger: () -> Trigger,
        @ViewBuilder content: () -> Content
    ) {
        _isOpen = isOpen
        self.keepMounted = keepMounted
        self.trigger = trigger()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AIECollapsibleTrigger(isOpen: $isOpen) { trigger }
            AIECollapsibleBody(isOpen: isOpen, keepMounted: keepMounted) { content }
        }
        .animation(nil, value: isOpen)
    }
}

struct AIECollapsibleTrigger<Label: View>: View {
    @Binding var isOpen: Bool
    @ViewBuilder var label: Label

    var body: some View {
        Button { isOpen.toggle() } label: { label }
            .buttonStyle(AIECollapsibleTriggerStyle())
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
    }
}

private struct AIECollapsibleTriggerStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .aieFocusRing()
            .aieHitTarget()
    }
}

struct AIECollapsibleBody<Content: View>: View {
    private let isOpen: Bool
    private let keepMounted: Bool
    private let content: Content

    @State private var isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isOpen: Bool, keepMounted: Bool, @ViewBuilder content: () -> Content) {
        self.isOpen = isOpen
        self.keepMounted = keepMounted
        self.content = content()
        _isVisible = State(initialValue: isOpen)
    }

    var body: some View {
        // The outer stack always exists, so `onChange` fires even with nothing mounted.
        VStack(alignment: .leading, spacing: 0) {
            if isOpen || keepMounted {
                VStack(alignment: .leading, spacing: AIESpace.s2) { content }
                    .opacity(isVisible ? 1 : 0)
                    .frame(height: isOpen ? nil : 0, alignment: .top)
                    .allowsHitTesting(isOpen)
                    .disabled(!isOpen)
                    .accessibilityHidden(!isOpen)
                    .transition(.identity)
            }
        }
        .onChange(of: isOpen) { _, open in
            if open && !reduceMotion {
                withAnimation(.easeOut(duration: AIEMotion.base)) { isVisible = true }
            } else {
                isVisible = open
            }
        }
    }
}
