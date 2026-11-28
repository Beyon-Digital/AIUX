import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public struct AIEMenuItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var label: String
    public var description: String?
    public var icon: AIEIconName?
    /// `nil` is a plain action. `true` or `false` makes a checkable choice.
    public var selected: Bool?
    public var disabled: Bool

    public init(
        id: String,
        label: String,
        description: String? = nil,
        icon: AIEIconName? = nil,
        selected: Bool? = nil,
        disabled: Bool = false
    ) {
        self.id = id
        self.label = label
        self.description = description
        self.icon = icon
        self.selected = selected
        self.disabled = disabled
    }
}

public struct AIEMenuGroup: Hashable, Sendable {
    public var label: String?
    public var items: [AIEMenuItem]

    public init(label: String? = nil, items: [AIEMenuItem]) {
        self.label = label
        self.items = items
    }
}

/// A system menu. Style the trigger with `.buttonStyle(.aie(.ghost, size: .sm))`.
/// Icon-only triggers need `.accessibilityLabel`.
public struct AIEMenu<Label: View>: View {
    private let groups: [AIEMenuGroup]
    private let onSelect: (AIEMenuItem) -> Void
    private let label: Label

    public init(
        groups: [AIEMenuGroup],
        onSelect: @escaping (AIEMenuItem) -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.groups = groups
        self.onSelect = onSelect
        self.label = label()
    }

    public var body: some View {
        Menu {
            // Groups are keyed by position: labels are optional and may repeat.
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                if let title = group.label {
                    Section(title) { rows(group.items) }
                } else {
                    Section { rows(group.items) }
                }
            }
        } label: {
            label
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        // Keeps the given order when the menu opens upwards, above a composer.
        .menuOrder(.fixed)
    }

    private func rows(_ items: [AIEMenuItem]) -> some View {
        ForEach(items) { item in
            Group {
                if let selected = item.selected {
                    // A toggle gives the system checkmark and selected semantics.
                    // Choosing the checked item reports it again; it never unchecks here.
                    Toggle(isOn: Binding(get: { selected }, set: { _ in onSelect(item) })) {
                        rowLabel(item)
                    }
                } else {
                    Button { onSelect(item) } label: { rowLabel(item) }
                }
            }
            .disabled(item.disabled)
        }
    }

    /// Plain texts and an image: system menus render these as title, subtitle and icon.
    @ViewBuilder private func rowLabel(_ item: AIEMenuItem) -> some View {
        Text(item.label)
        if let description = item.description { Text(description) }
        if let icon = item.icon { Image(aieMenuIcon: icon) }
    }
}

extension Image {
    /// System menus cannot draw shapes, so the Lucide path becomes a template image.
    init(aieMenuIcon name: AIEIconName) {
        let size = CGSize(width: AIESize.icon, height: AIESize.icon)
        let draw: (CGContext) -> Void = { context in
            context.scaleBy(x: size.width / 24, y: size.height / 24)
            context.addPath(name.path.cgPath)
            context.setLineWidth(2)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.setStrokeColor(gray: 0, alpha: 1)
            context.strokePath()
        }
        #if canImport(UIKit)
        let image = UIGraphicsImageRenderer(size: size).image { draw($0.cgContext) }
        self = Image(uiImage: image.withRenderingMode(.alwaysTemplate)).renderingMode(.template)
        #else
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(context)
            return true
        }
        image.isTemplate = true
        self = Image(nsImage: image).renderingMode(.template)
        #endif
    }
}
