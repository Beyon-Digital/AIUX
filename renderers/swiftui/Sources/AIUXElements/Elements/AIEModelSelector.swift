import SwiftUI

// MARK: - Presentation

/// Titles and menu groups of a model picker.
public struct AIEModelSelectorPresentation: Equatable, Sendable {
    /// The selected model's name, or "Select model".
    public var title: String
    /// Models by provider, in order of first appearance.
    public var groups: [AIEMenuGroup]
    /// Present only when there are efforts to choose from.
    public var effortTitle: String?
    public var effortGroups: [AIEMenuGroup]

    public init(data: AIEModelSelectorData) {
        title = data.models.first { $0.id == data.selectedModelId }?.name ?? "Select model"

        var providers: [String] = []
        var items: [String: [AIEMenuItem]] = [:]
        for model in data.models {
            let provider = model.provider ?? ""
            if items[provider] == nil { providers.append(provider) }
            items[provider, default: []].append(AIEMenuItem(
                id: model.id,
                label: model.name,
                description: model.description,
                selected: model.id == data.selectedModelId
            ))
        }
        groups = providers.map { AIEMenuGroup(label: $0.isEmpty ? nil : $0, items: items[$0] ?? []) }

        let efforts = data.efforts ?? []
        if efforts.isEmpty {
            effortTitle = nil
            effortGroups = []
        } else {
            effortTitle = efforts.first { $0.id == data.selectedEffortId }?.label ?? "Select effort"
            effortGroups = [AIEMenuGroup(label: "Effort", items: efforts.map {
                AIEMenuItem(id: $0.id, label: $0.label, selected: $0.id == data.selectedEffortId)
            })]
        }
    }

    /// `aiux.model.select` for a chosen model.
    public static func modelEvent(_ modelID: String) -> AIEEvent {
        AIEEvent("aiux.model.select", ["modelId": .string(modelID)])
    }

    /// `aiux.effort.select` for a chosen effort.
    public static func effortEvent(_ effortID: String) -> AIEEvent {
        AIEEvent("aiux.effort.select", ["effortId": .string(effortID)])
    }
}

// MARK: - Slots

/// One system menu behind a ghost button that shows the current choice.
///
///     AIEModelSelector(title: "Fast", accessibilityLabel: "Model: Fast", groups: groups) { id in
///         select(id)
///     }
public struct AIEModelSelector: View {
    private let title: String
    private let accessibilityLabel: String
    private let groups: [AIEMenuGroup]
    private let onSelect: (String) -> Void

    public init(
        title: String,
        accessibilityLabel: String,
        groups: [AIEMenuGroup],
        onSelect: @escaping (String) -> Void
    ) {
        self.title = title
        self.accessibilityLabel = accessibilityLabel
        self.groups = groups
        self.onSelect = onSelect
    }

    public var body: some View {
        AIEMenu(groups: groups, onSelect: { onSelect($0.id) }) {
            Text(title)
                .lineLimit(1)
                .truncationMode(.tail)
            AIEIcon(.chevronDown)
        }
        .buttonStyle(.aie(.ghost, size: .sm))
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Data view

/// The model menu and, when the data has efforts, the effort menu. Renders
/// nothing without models. `.disabled(true)` disables both.
public struct AIEModelSelectorView: View {
    private let data: AIEModelSelectorData
    private let onEvent: AIEEventHandler

    public init(data: AIEModelSelectorData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        if !data.models.isEmpty {
            let presentation = AIEModelSelectorPresentation(data: data)
            HStack(spacing: AIESpace.s1) {
                AIEModelSelector(
                    title: presentation.title,
                    accessibilityLabel: "Model: \(presentation.title)",
                    groups: presentation.groups
                ) { onEvent(AIEModelSelectorPresentation.modelEvent($0)) }
                if let effort = presentation.effortTitle {
                    AIEModelSelector(
                        title: effort,
                        accessibilityLabel: "Effort: \(effort)",
                        groups: presentation.effortGroups
                    ) { onEvent(AIEModelSelectorPresentation.effortEvent($0)) }
                }
            }
        }
    }
}
