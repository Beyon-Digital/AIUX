import SwiftUI

// MARK: - Presentation

/// Usage percentage, compact token counts and the optional detail rows.
public struct AIEContextPresentation: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public var label: String
        public var value: String
    }

    /// "N% context" for the trigger.
    public var title: String
    /// 0 to 100.
    public var percent: Int
    public var usedText: String
    public var maxText: String
    /// Only the rows whose data is present. Zero counts are shown.
    public var rows: [Row]

    public init(data: AIEContextData) {
        let ratio = data.maxTokens > 0 ? Double(data.usedTokens) / Double(data.maxTokens) * 100 : 0
        percent = Swift.min(100, Swift.max(0, Int(ratio.rounded())))
        title = "\(percent)% context"
        usedText = Self.compact(data.usedTokens)
        maxText = Self.compact(data.maxTokens)

        var rows: [Row] = []
        let counts: [(String, Int?)] = [
            ("Input", data.inputTokens),
            ("Output", data.outputTokens),
            ("Reasoning", data.reasoningTokens),
            ("Cached", data.cachedTokens),
        ]
        for (label, value) in counts {
            if let value { rows.append(Row(label: label, value: Self.compact(value))) }
        }
        if let cost = data.costUsd {
            rows.append(Row(label: "Cost", value: Self.dollars(cost)))
        }
        self.rows = rows
    }

    // en_US, matching the web twin's Intl formatting: "12.3K", "196", "$0.0421".
    private static func compact(_ value: Int) -> String {
        Double(value).formatted(
            .number
                .notation(.compactName)
                .precision(.fractionLength(0...1))
                .locale(Locale(identifier: "en_US"))
        )
    }

    private static func dollars(_ value: Double) -> String {
        value.formatted(
            .currency(code: "USD")
                .precision(.fractionLength(2...4))
                .locale(Locale(identifier: "en_US"))
        )
    }
}

// MARK: - Slots

/// Label, used / max and a meter, then the detail rows.
private struct AIEContextDetails: View {
    let presentation: AIEContextPresentation

    @AIEColors private var colors

    var body: some View {
        VStack(alignment: .leading, spacing: AIESpace.s3) {
            HStack(alignment: .firstTextBaseline, spacing: AIESpace.s4) {
                Text("Context")
                    .aieText(.sm, weight: .medium)
                    .foregroundStyle(colors.popoverForeground)
                Spacer(minLength: AIESpace.s2)
                Text("\(presentation.usedText) / \(presentation.maxText)")
                    .aieText(.sm)
                    .monospacedDigit()
                    .foregroundStyle(colors.mutedForeground)
            }
            AIEProgress(value: Double(presentation.percent) / 100, label: "Context used")
            if !presentation.rows.isEmpty {
                VStack(alignment: .leading, spacing: AIESpace.s2) {
                    ForEach(presentation.rows, id: \.label) { row in
                        HStack(alignment: .firstTextBaseline, spacing: AIESpace.s4) {
                            Text(row.label)
                                .foregroundStyle(colors.mutedForeground)
                            Spacer(minLength: AIESpace.s2)
                            Text(row.value)
                                .monospacedDigit()
                        }
                        .aieText(.sm)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Data view

/// Token usage as an outline "N% context" button that opens a popover (a sheet on iPhone).
/// Nothing is emitted; the card is informational.
///
///     AIEContextView(data: AIEContextData(usedTokens: 12_300, maxTokens: 200_000))
public struct AIEContextView: View {
    private let data: AIEContextData

    @State private var isPresented = false

    public init(data: AIEContextData) {
        self.data = data
    }

    public var body: some View {
        let presentation = AIEContextPresentation(data: data)
        AIEPopover(
            isPresented: $isPresented,
            trigger: { Text(presentation.title) },
            content: { AIEContextDetails(presentation: presentation) }
        )
        .buttonStyle(.aie(.outline, size: .sm))
    }
}
