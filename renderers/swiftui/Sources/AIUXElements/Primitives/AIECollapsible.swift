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

/// A trigger button above content that opens by height and fades in. Content that
/// grows while open resizes at once. `.aieMotion(_:)` sets the timing.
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

/// The content under a trigger: clipped height and opacity motion between closed and open.
/// First appearance is never animated.
struct AIECollapsibleBody<Content: View>: View {
    private let isOpen: Bool
    private let keepMounted: Bool
    private let content: Content

    /// The target of the motion. It follows `isOpen` one update later.
    @State private var isRevealed: Bool
    /// Keeps closing content alive until it has gone.
    @State private var isMounted: Bool
    /// Tells a finished close whether it is still the latest change.
    @State private var changes = 0
    @AIECollapseMotion private var motion

    init(isOpen: Bool, keepMounted: Bool, @ViewBuilder content: () -> Content) {
        self.isOpen = isOpen
        self.keepMounted = keepMounted
        self.content = content()
        _isRevealed = State(initialValue: isOpen)
        _isMounted = State(initialValue: isOpen)
    }

    var body: some View {
        let progress: CGFloat = isRevealed ? 1 : 0
        // The layout always exists, so `onChange` fires even with nothing mounted
        // and the height has somewhere to start from.
        AIECollapseLayout(progress: progress) {
            if isOpen || isMounted || keepMounted {
                VStack(alignment: .leading, spacing: AIESpace.s2) { content }
                    .disabled(!isOpen)
                    .environment(\.aieIsClosing, !isOpen && isMounted)
                    .transition(.identity)
            }
        }
        .opacity(progress)
        .clipShape(AIECollapseClip(progress: progress))
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
        .onChange(of: isOpen) { _, open in reveal(open) }
    }

    private func reveal(_ open: Bool) {
        changes += 1
        let change = changes
        if open { isMounted = true }
        guard let animation = motion.animation(opening: open) else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                isRevealed = open
                isMounted = open
            }
            return
        }
        withAnimation(animation) {
            isRevealed = open
        } completion: {
            if !open && change == changes { isMounted = false }
        }
    }
}

private struct AIEClosingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True while content is disabled only because it is on its way out, so
    /// controls fade with it instead of also dimming.
    var aieIsClosing: Bool {
        get { self[AIEClosingKey.self] }
        set { self[AIEClosingKey.self] = newValue }
    }
}

/// Takes `progress` of its subview's height. The subview keeps its full height,
/// placed from the top, so text and code never reflow while the height moves.
struct AIECollapseLayout: Layout {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: size.height * progress)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

/// Clips top and bottom only while the height is short of full, so focus rings
/// stay whole once open.
private struct AIECollapseClip: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let outset = AIESpace.s1
        return Path(rect.insetBy(dx: -outset, dy: progress < 1 ? 0 : -outset))
    }
}
