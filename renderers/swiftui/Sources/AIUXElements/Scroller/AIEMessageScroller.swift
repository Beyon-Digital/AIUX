import SwiftUI

/// A conversation list that follows streaming content only while the reader is at
/// the end, settles each new anchor row near the top, and keeps the visible row
/// still when history is prepended.
///
/// Rows are laid out eagerly: with a lazy stack, estimated heights of tall
/// streamed replies leave blank screens and ignored jumps. Page very long
/// histories by prepending older messages.
///
/// `configuration` is read when the view first appears. To open a different
/// conversation with fresh state, give the scroller a new `.id(_:)`.
public struct AIEMessageScroller<Items, Row>: View
where Items: RandomAccessCollection, Items.Element: Identifiable,
      Items.Element.ID: Sendable, Row: View {
    private let items: Items
    private let isAnchor: (Items.Element) -> Bool
    private let controller: AIEScrollController?
    private let row: (Items.Element) -> Row

    @State private var model: AIEScrollerModel<Items.Element.ID>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        items: Items,
        configuration: AIEScrollerConfiguration = AIEScrollerConfiguration(),
        isAnchor: @escaping (Items.Element) -> Bool,
        controller: AIEScrollController? = nil,
        @ViewBuilder row: @escaping (Items.Element) -> Row
    ) {
        self.items = items
        self.isAnchor = isAnchor
        self.controller = controller
        self.row = row
        _model = State(initialValue: AIEScrollerModel(
            configuration: configuration,
            lastAnchor: configuration.defaultPosition == .lastAnchor
                ? items.last(where: isAnchor)?.id : nil
        ))
    }

    public var body: some View {
        let ids = items.map(\.id)
        // Read here so a scroll made in code redraws the view: a custom binding's
        // getter runs outside observation tracking.
        let position = model.position

        ScrollView(.vertical) {
            VStack(spacing: AIESpace.s6) {
                ForEach(items) { item in
                    measuredRow(item)
                }
            }
            .scrollTargetLayout()
            .frame(maxWidth: .infinity)
            .padding(AIESpace.s4)
            .coordinateSpace(.named(AIEScrollerModel<Items.Element.ID>.contentSpace))
            .padding(.bottom, model.spacer)
        }
        .scrollPosition(model.binding(reading: position))
        .defaultScrollAnchor(
            model.configuration.defaultPosition == .end ? .bottom : .top, for: .initialOffset
        )
        // Bottom keeps the live edge while following; top leaves the reader be.
        .defaultScrollAnchor(model.pinsToEnd ? .bottom : .top, for: .sizeChanges)
        .onScrollGeometryChange(for: AIEScrollMetrics.self) { geometry in
            // `containerSize` already excludes the insets of bars and keyboards.
            AIEScrollMetrics(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                contentHeight: geometry.contentSize.height,
                viewportHeight: geometry.containerSize.height
            )
        } action: { _, metrics in
            model.geometryChanged(metrics)
        }
        .onScrollPhaseChange { _, phase in
            model.phaseChanged(phase)
        }
        .onScrollTargetVisibilityChange(idType: Items.Element.ID.self, threshold: 0.01) { visible in
            model.visibilityChanged(visible)
        }
        .opacity(model.isPositioned ? 1 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Messages")
        .overlay(alignment: .bottom) { scrollButton }
        .onAppear {
            model.reduceMotion = reduceMotion
            model.appear(ids: ids, anchors: anchorIDs)
            model.attach(controller)
        }
        .onDisappear { model.detach() }
        .onChange(of: ids) { _, newIDs in
            model.update(ids: newIDs, anchors: anchorIDs)
        }
        .onChange(of: reduceMotion) { _, value in
            model.reduceMotion = value
        }
        .onChange(of: controller.map(ObjectIdentifier.init)) {
            model.attach(controller)
        }
        .task(id: model.isPositioned) {
            guard !model.isPositioned else { return }
            // One frame for the rows to report their heights.
            try? await Task.sleep(for: .milliseconds(50))
            model.finishOpening()
        }
    }

    private var anchorIDs: Set<Items.Element.ID> {
        Set(items.lazy.filter(isAnchor).map(\.id))
    }

    private func measuredRow(_ item: Items.Element) -> some View {
        let id = item.id
        let space = AIEScrollerModel<Items.Element.ID>.contentSpace
        return row(item)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(space))
            } action: { frame in
                model.rowFrameChanged(id, frame)
            }
    }

    private var scrollButton: some View {
        ZStack {
            if model.showsButton {
                Button {
                    model.scrollToEnd()
                } label: {
                    AIEIcon(.arrowDown)
                }
                .buttonStyle(AIEScrollButtonStyle())
                .accessibilityLabel("Scroll to end")
                .help("Scroll to end")
                .transition(reduceMotion ? .identity : .opacity.combined(with: .scale))
            }
        }
        .padding(.bottom, AIESpace.s2)
        .animation(reduceMotion ? nil : .easeOut(duration: AIEMotion.base), value: model.showsButton)
    }
}

/// Round outline button with a 44 pt target.
private struct AIEScrollButtonStyle: ButtonStyle {
    @AIEColors private var colors
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(colors.foreground)
            .frame(width: AIESize.control, height: AIESize.control)
            // The accent is translucent in some themes, so keep an opaque base.
            .background {
                Circle().fill(colors.background)
                if configuration.isPressed || isHovered { Circle().fill(colors.accent) }
            }
            .overlay { Circle().strokeBorder(colors.border, lineWidth: 1) }
            .frame(width: AIESize.control + AIESpace.s1, height: AIESize.control + AIESpace.s1)
            .contentShape(Circle())
            .onHover { isHovered = $0 }
    }
}
