import SwiftUI

/// A popover on regular width and a bottom sheet with detents on compact width.
/// The trigger is a button label; style it with `.buttonStyle(.aie(...))`.
///
/// The popover closes with an outside tap or Escape. The sheet closes by
/// swiping down, the VoiceOver escape gesture or its Close button.
public struct AIEPopover<Trigger: View, Content: View>: View {
    @Binding private var isPresented: Bool
    private let width: CGFloat
    private let detents: Set<PresentationDetent>
    private let trigger: Trigger
    private let content: Content

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @AIEColors private var colors

    /// `width` applies to the popover; the sheet fills the screen width.
    public init(
        isPresented: Binding<Bool>,
        width: CGFloat = 256,
        detents: Set<PresentationDetent> = [.medium, .large],
        @ViewBuilder trigger: () -> Trigger,
        @ViewBuilder content: () -> Content
    ) {
        _isPresented = isPresented
        self.width = width
        self.detents = detents
        self.trigger = trigger()
        self.content = content()
    }

    // Read at the anchor: inside a popover the size class is always compact.
    private var isSheet: Bool {
        #if os(iOS)
        horizontalSizeClass == .compact
        #else
        false
        #endif
    }

    public var body: some View {
        Button { isPresented = true } label: { trigger }
            .popover(isPresented: $isPresented) {
                presented
                    .foregroundStyle(colors.popoverForeground)
                    .presentationCompactAdaptation(.sheet)
                    .presentationDetents(detents)
                    .presentationDragIndicator(.visible)
                    .presentationBackground(colors.popover)
                    .accessibilityAction(.escape) { isPresented = false }
            }
    }

    @ViewBuilder private var presented: some View {
        if isSheet {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { isPresented = false } label: { AIEIcon(.x) }
                        .buttonStyle(.aie(.ghost, size: .iconSm))
                        .accessibilityLabel("Close")
                        .keyboardShortcut(.cancelAction)
                }
                .padding([.top, .horizontal], AIESpace.s3)
                ScrollView { padded }
            }
        } else {
            // Scrolls only when the content is taller than the room available.
            ViewThatFits(in: .vertical) {
                padded.fixedSize(horizontal: false, vertical: true)
                ScrollView { padded }
            }
            .frame(width: width)
        }
    }

    private var padded: some View {
        VStack(alignment: .leading, spacing: AIESpace.s2) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AIESpace.s4)
    }
}
