import SwiftUI

/// A column of trace lines and collapsibles.
public struct AIETrace<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AIESpace.s2) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public enum AIETraceStatus: CaseIterable, Sendable {
    case done, running, error, pending

    /// Spoken after the title, so state never relies on colour or motion.
    var accessibilityText: String? {
        switch self {
        case .done: nil
        case .running: "In progress"
        case .error: "Failed"
        case .pending: "Pending"
        }
    }
}

/// Icon, one-line title and an optional short description.
///
///     AIETraceLine(status: .running, icon: .search, title: "Searching", description: "3s")
///     AIETraceLine(status: .running, title: "Thinking") { AIESpinner() }
public struct AIETraceLine<Icon: View>: View {
    private let status: AIETraceStatus
    private let title: String
    private let description: String?
    private let icon: Icon

    @AIEColors private var colors

    public init(
        status: AIETraceStatus = .done,
        title: String,
        description: String? = nil,
        @ViewBuilder icon: () -> Icon
    ) {
        self.status = status
        self.title = title
        self.description = description
        self.icon = icon()
    }

    public var body: some View {
        HStack(spacing: AIESpace.s2) {
            icon
            Text(title)
                .lineLimit(1)
                .truncationMode(.tail)
                .aieShimmer(active: status == .running)
            if let description {
                Text(description)
                    .monospacedDigit()
                    .foregroundStyle(colors.mutedForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
            }
        }
        .aieText(.sm)
        .foregroundStyle(status == .error ? colors.destructive : colors.mutedForeground)
        .opacity(status == .pending ? 0.6 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, description, status.accessibilityText].compactMap { $0 }.joined(separator: ", "))
    }
}

public extension AIETraceLine where Icon == AIEIcon? {
    /// An error line without an icon gets circle-x.
    init(status: AIETraceStatus = .done, icon: AIEIconName? = nil, title: String, description: String? = nil) {
        self.init(status: status, title: title, description: description) {
            (icon ?? (status == .error ? .circleX : nil)).map { AIEIcon($0) }
        }
    }
}

/// A trace line that opens to show detail. Closed by default.
///
/// Without `open`, it follows `automaticOpen` until the reader toggles; then their choice wins.
/// With `open`, the caller owns the state. `accessory` sits beside the trigger, not inside it.
///
///     AIETraceCollapsible(automaticOpen: isRunning, icon: .terminal, title: "Ran ls") {
///         Text(output)
///     } accessory: {
///         Button { copy() } label: { AIEIcon(.copy) }
///             .buttonStyle(.aie(.ghost, size: .iconXs))
///             .accessibilityLabel("Copy")
///     }
public struct AIETraceCollapsible<Icon: View, Content: View, Accessory: View>: View {
    private let open: Binding<Bool>?
    private let automaticOpen: Bool
    private let status: AIETraceStatus
    private let title: String
    private let description: String?
    private let keepMounted: Bool
    private let content: Content
    private let icon: Icon
    private let accessory: Accessory

    @State private var openState = AIEOpenState()
    @AIECollapseMotion private var motion
    @AIEColors private var colors

    public init(
        open: Binding<Bool>? = nil,
        automaticOpen: Bool = false,
        status: AIETraceStatus = .done,
        title: String,
        description: String? = nil,
        keepMounted: Bool = false,
        @ViewBuilder content: () -> Content,
        @ViewBuilder icon: () -> Icon,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.open = open
        self.automaticOpen = automaticOpen
        self.status = status
        self.title = title
        self.description = description
        self.keepMounted = keepMounted
        self.content = content()
        self.icon = icon()
        self.accessory = accessory()
    }

    private var isOpen: Binding<Bool> {
        if let open { return open }
        var state = openState
        state.automatic = automaticOpen
        return Binding(get: { state.isOpen }, set: { openState.isOpen = $0 })
    }

    public var body: some View {
        let isOpen = isOpen
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: AIESpace.s2) {
                AIECollapsibleTrigger(isOpen: isOpen) {
                    HStack(spacing: AIESpace.s2) {
                        AIETraceLine(status: status, title: title, description: description) { icon }
                        AIEIcon(.chevronRight)
                            .foregroundStyle(status == .error ? colors.destructive : colors.mutedForeground)
                            .rotationEffect(.degrees(isOpen.wrappedValue ? 90 : 0))
                            .animation(motion.animation(opening: isOpen.wrappedValue), value: isOpen.wrappedValue)
                    }
                }
                Spacer(minLength: 0)
                accessory
            }
            AIECollapsibleBody(isOpen: isOpen.wrappedValue, keepMounted: keepMounted) {
                // 7 pt centres the 1 pt rule under the 16 pt icon.
                VStack(alignment: .leading, spacing: AIESpace.s2) { content }
                    .aieText(.sm)
                    .foregroundStyle(colors.mutedForeground)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, AIESpace.s4)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(colors.border).frame(width: 1)
                    }
                    .padding(.leading, 7)
                    .padding(.top, AIESpace.s2)
                    .padding(.bottom, AIESpace.s1)
            }
        }
    }
}

public extension AIETraceCollapsible where Icon == AIEIcon?, Accessory == EmptyView {
    init(
        open: Binding<Bool>? = nil,
        automaticOpen: Bool = false,
        status: AIETraceStatus = .done,
        icon: AIEIconName? = nil,
        title: String,
        description: String? = nil,
        keepMounted: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.init(open: open, automaticOpen: automaticOpen, status: status, icon: icon, title: title,
                  description: description, keepMounted: keepMounted, content: content) { EmptyView() }
    }
}

public extension AIETraceCollapsible where Icon == AIEIcon? {
    /// An error line without an icon gets circle-x.
    init(
        open: Binding<Bool>? = nil,
        automaticOpen: Bool = false,
        status: AIETraceStatus = .done,
        icon: AIEIconName? = nil,
        title: String,
        description: String? = nil,
        keepMounted: Bool = false,
        @ViewBuilder content: () -> Content,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.init(open: open, automaticOpen: automaticOpen, status: status, title: title,
                  description: description, keepMounted: keepMounted, content: content,
                  icon: { (icon ?? (status == .error ? .circleX : nil)).map { AIEIcon($0) } },
                  accessory: accessory)
    }
}

public extension AIETraceCollapsible where Accessory == EmptyView {
    /// Custom icon view, such as `AIESpinner()`.
    init(
        open: Binding<Bool>? = nil,
        automaticOpen: Bool = false,
        status: AIETraceStatus = .done,
        title: String,
        description: String? = nil,
        keepMounted: Bool = false,
        @ViewBuilder content: () -> Content,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(open: open, automaticOpen: automaticOpen, status: status, title: title,
                  description: description, keepMounted: keepMounted, content: content,
                  icon: icon, accessory: { EmptyView() })
    }
}
