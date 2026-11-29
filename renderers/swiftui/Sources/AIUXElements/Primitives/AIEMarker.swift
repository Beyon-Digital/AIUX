import SwiftUI

public enum AIEMarkerVariant: CaseIterable, Sendable {
    /// Inline note.
    case `default`
    /// Label above a bottom rule.
    case border
    /// Centred label between two rules.
    case separator
}

/// Inline divider or note in a transcript, such as a checkpoint or a time marker.
/// `running` shimmers the label and is spoken as "In progress".
///
///     AIEMarker("Checkpoint saved", variant: .separator, icon: .bookmark) {
///         Button("Restore") { }.buttonStyle(.aie(.outline, size: .xs))
///     }
public struct AIEMarker<Trailing: View>: View {
    private let text: String
    private let variant: AIEMarkerVariant
    private let icon: AIEIconName?
    private let running: Bool
    private let trailing: Trailing

    @AIEColors private var colors

    public init(
        _ text: String,
        variant: AIEMarkerVariant = .default,
        icon: AIEIconName? = nil,
        running: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.text = text
        self.variant = variant
        self.icon = icon
        self.running = running
        self.trailing = trailing()
    }

    public var body: some View {
        switch variant {
        case .default:
            HStack(spacing: AIESpace.s2) {
                label
                Spacer(minLength: AIESpace.s2)
                trailing
            }
        case .border:
            VStack(spacing: AIESpace.s2) {
                HStack(spacing: AIESpace.s2) {
                    label
                    Spacer(minLength: AIESpace.s2)
                    trailing
                }
                Rectangle()
                    .fill(colors.border)
                    .frame(height: 1)
                    .accessibilityHidden(true)
            }
        case .separator:
            // The label takes its width first; the rules share what is left.
            HStack(spacing: AIESpace.s3) {
                rule
                label.lineLimit(1).layoutPriority(1)
                rule
                trailing.fixedSize().layoutPriority(2)
            }
        }
    }

    private var label: some View {
        HStack(spacing: AIESpace.s2) {
            if let icon {
                AIEIcon(icon)
            }
            Text(text)
                .aieText(.sm)
        }
        .foregroundStyle(colors.mutedForeground)
        .aieShimmer(active: running)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityValue(running ? "In progress" : "")
    }

    private var rule: some View {
        Rectangle()
            .fill(colors.border)
            .frame(minWidth: AIESpace.s4, maxWidth: .infinity)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

extension AIEMarker where Trailing == EmptyView {
    public init(_ text: String, variant: AIEMarkerVariant = .default, icon: AIEIconName? = nil, running: Bool = false) {
        self.init(text, variant: variant, icon: icon, running: running) { EmptyView() }
    }
}
