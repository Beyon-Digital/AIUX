import SwiftUI

/// One message in a transcript: optional avatar, header, content and footer.
/// `align: .end` mirrors the row so the avatar sits on the trailing side.
///
///     AIEMessageRow(align: .start, header: "Assistant", avatar: { Circle().fill(.gray) }, footer: {
///         Text("12:04")
///     }) {
///         AIEBubble(variant: .ghost) { Text("Here is the summary.") }
///     }
public struct AIEMessageRow<Avatar: View, Footer: View, Content: View>: View {
    private let align: AIEAlign
    private let header: String?
    private let avatar: Avatar
    private let footer: Footer
    private let content: Content

    @AIEColors private var colors

    public init(
        align: AIEAlign = .start,
        header: String? = nil,
        @ViewBuilder avatar: () -> Avatar,
        @ViewBuilder footer: () -> Footer,
        @ViewBuilder content: () -> Content
    ) {
        self.align = align
        self.header = header
        self.avatar = avatar()
        self.footer = footer()
        self.content = content()
    }

    private var isEnd: Bool { align == .end }

    public var body: some View {
        HStack(alignment: .bottom, spacing: AIESpace.s2) {
            if isEnd {
                column
                avatarSlot
            } else {
                avatarSlot
                column
            }
        }
        .frame(maxWidth: .infinity, alignment: isEnd ? .trailing : .leading)
    }

    @ViewBuilder
    private var avatarSlot: some View {
        if Avatar.self != EmptyView.self {
            avatar
                .frame(width: AIESpace.s8, height: AIESpace.s8)
                .clipShape(Circle())
        }
    }

    private var column: some View {
        VStack(alignment: isEnd ? .trailing : .leading, spacing: AIESpace.s2) {
            if let header {
                Text(header)
                    .aieText(.xs, weight: .medium)
                    .foregroundStyle(colors.mutedForeground)
                    .padding(.horizontal, AIESpace.s3)
            }
            content
            if Footer.self != EmptyView.self {
                footer
                    .aieText(.xs)
                    .foregroundStyle(colors.mutedForeground)
                    .padding(.horizontal, AIESpace.s3)
                    .frame(maxWidth: .infinity, alignment: isEnd ? .trailing : .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: isEnd ? .trailing : .leading)
    }
}

extension AIEMessageRow where Avatar == EmptyView, Footer == EmptyView {
    public init(
        align: AIEAlign = .start,
        header: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.init(align: align, header: header, avatar: { EmptyView() }, footer: { EmptyView() }, content: content)
    }
}
