import SwiftUI

/// Outline row with optional icon, title, description and trailing actions.
/// Actions sit at the trailing edge when they fit and wrap below on narrow widths.
///
///     AIEItem(title: "Approval needed", description: "Run the build script?", icon: .terminal) {
///         Button("Deny") { }.buttonStyle(.aie(.outline, size: .sm))
///         Button("Approve") { }.buttonStyle(.aie(.primary, size: .sm))
///     }
public struct AIEItem<Actions: View>: View {
    private let title: String
    private let description: String?
    private let icon: AIEIconName?
    private let actions: Actions
    private var detail: AnyView?

    @AIEColors private var colors

    public init(
        title: String,
        description: String? = nil,
        icon: AIEIconName? = nil,
        @ViewBuilder actions: () -> Actions
    ) {
        self.title = title
        self.description = description
        self.icon = icon
        self.actions = actions()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: AIERadius.lg)
        Group {
            if let detail {
                // The actions come after the detail, so it is read before deciding.
                VStack(alignment: .leading, spacing: AIESpace.s3) {
                    summary
                    detail
                    actions
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: AIESpace.s3) {
                        summary
                            .frame(maxWidth: .infinity, alignment: .leading)
                        actions
                    }
                    VStack(alignment: .leading, spacing: AIESpace.s3) {
                        summary
                        actions
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(AIESpace.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            shape.strokeBorder(colors.border, lineWidth: 1)
        }
    }

    /// Full-width content between the summary and the actions.
    func detail(_ view: AnyView?) -> Self {
        var item = self
        item.detail = view
        return item
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: AIESpace.s3) {
            if let icon {
                AIEIcon(icon)
                    .foregroundStyle(colors.foreground)
            }
            VStack(alignment: .leading, spacing: AIESpace.s1) {
                Text(title)
                    .aieText(.sm, weight: .medium)
                    .foregroundStyle(colors.foreground)
                    .fixedSize(horizontal: false, vertical: true)
                if let description {
                    Text(description)
                        .aieText(.sm)
                        .foregroundStyle(colors.mutedForeground)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

extension AIEItem where Actions == EmptyView {
    public init(title: String, description: String? = nil, icon: AIEIconName? = nil) {
        self.init(title: title, description: description, icon: icon) { EmptyView() }
    }
}
