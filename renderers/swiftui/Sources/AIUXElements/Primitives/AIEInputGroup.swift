import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What a Return press does in a multiline input.
public enum AIEReturnKeyAction: Equatable, Sendable {
    case submit
    case newline
    /// An input method is composing: the key confirms its text.
    case inputMethod
}

public enum AIEReturnKey {
    /// Hardware Return submits; Shift or Option + Return inserts a newline.
    /// Software keyboard Return inserts a newline. Composition always wins.
    public static func action(
        isHardwareKeyboard: Bool,
        shift: Bool = false,
        option: Bool = false,
        hasMarkedText: Bool = false
    ) -> AIEReturnKeyAction {
        if hasMarkedText { return .inputMethod }
        if !isHardwareKeyboard || shift || option { return .newline }
        return .submit
    }
}

enum AIEInputMetrics {
    /// Height of a text area that grows with its content up to `maxLines`.
    static func height(content: CGFloat, lineHeight: CGFloat, maxLines: Int, inset: CGFloat) -> CGFloat {
        let minimum = (lineHeight + inset * 2).rounded(.up)
        let maximum = (lineHeight * CGFloat(max(1, maxLines)) + inset * 2).rounded(.up)
        return min(max(content.rounded(.up), minimum), maximum)
    }

    /// A usable layout width for any SwiftUI proposal, including nil, zero and infinity.
    static func width(proposed: CGFloat?, current: CGFloat) -> CGFloat {
        if let proposed, proposed.isFinite { return max(proposed, inset * 2 + 1) }
        return current > 0 ? current : AIESize.column
    }

    static let inset = AIESpace.s3
}

/// A bordered, auto-growing text area with addons above and below it.
/// The ring is drawn around the whole container while the text area has focus.
/// `.aieComposerStyle(_:)` chooses between the bordered and the Liquid Glass surface.
///
/// `onSubmit` fires for hardware Return only. It also fires for empty text,
/// so the caller decides whether there is something to send.
/// `disabled` disables the text area; `.disabled(true)` also disables the addons.
///
/// For interactive keyboard dismissal, add
/// `.scrollDismissesKeyboard(.interactively)` to the scroll view above.
public struct AIEInputGroup<BlockStart: View, BlockEnd: View>: View {
    @Binding private var text: String
    private let placeholder: String
    private let maxLines: Int
    private let disabled: Bool
    private let onSubmit: () -> Void
    private let blockStart: BlockStart
    private let blockEnd: BlockEnd

    @State private var isFocused = false
    @ScaledMetric(relativeTo: .body) private var fontSize: CGFloat = 16
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.aieComposerStyle) private var composerStyle
    @Environment(\.aieComposerInChat) private var inChat

    public init(
        text: Binding<String>,
        placeholder: String = "Send a message",
        maxLines: Int = 6,
        disabled: Bool = false,
        onSubmit: @escaping () -> Void,
        @ViewBuilder blockStart: () -> BlockStart = { EmptyView() },
        @ViewBuilder blockEnd: () -> BlockEnd = { EmptyView() }
    ) {
        _text = text
        self.placeholder = placeholder
        self.maxLines = maxLines
        self.disabled = disabled
        self.onSubmit = onSubmit
        self.blockStart = blockStart()
        self.blockEnd = blockEnd()
    }

    @Environment(\.aieTheme) private var theme
    @AIEColors private var colors

    private var isInputDisabled: Bool { disabled || !isEnabled }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // An addon with no views takes no space.
            Group(subviews: blockStart) { views in
                if !views.isEmpty {
                    HStack(spacing: AIESpace.s2) { views }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.top, .horizontal], AIESpace.s3)
                }
            }
            textArea
            Group(subviews: blockEnd) { views in
                if !views.isEmpty {
                    HStack(spacing: AIESpace.s1) { views }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.bottom, .horizontal], AIESpace.s2)
                }
            }
        }
        .modifier(AIEInputGroupSurface(
            glass: composerStyle.usesGlass(inChat: inChat),
            focused: isFocused && !isInputDisabled))
    }

    private var textArea: some View {
        AIETextArea(
            text: $text,
            fontSize: fontSize,
            fontName: theme.fonts.sans?.regular,
            color: colors.foreground,
            maxLines: maxLines,
            disabled: isInputDisabled,
            label: placeholder,
            onSubmit: onSubmit,
            onFocusChange: { isFocused = $0 }
        )
        .overlay(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(theme.fonts.font(.base, size: fontSize))
                    .foregroundStyle(colors.mutedForeground)
                    .lineLimit(1)
                    .padding(AIEInputMetrics.inset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .opacity(isInputDisabled ? 0.5 : 1)
    }
}

/// The container: a bordered fill, or the system's glass. Controls inside stay plain.
private struct AIEInputGroupSurface: ViewModifier {
    let glass: Bool
    let focused: Bool

    /// SPEC size for the glass composer.
    private static var glassRadius: CGFloat { 24 }

    @Environment(\.colorScheme) private var scheme
    @AIEColors private var colors

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, *), glass {
            let shape = RoundedRectangle(cornerRadius: Self.glassRadius, style: .continuous)
            content
                .glassEffect(.regular.interactive(), in: shape)
                .overlay { ring(shape) }
        } else {
            solid(content)
        }
        #else
        solid(content)
        #endif
    }

    private func solid(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: AIERadius.lg)
        return content
            .background(scheme == .dark ? colors.input.opacity(0.3) : colors.background, in: shape)
            .overlay {
                shape.strokeBorder(scheme == .dark ? colors.input : colors.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .overlay { ring(shape) }
    }

    @ViewBuilder private func ring(_ shape: RoundedRectangle) -> some View {
        if focused {
            // Inside the edge, so a host that clips to the composer keeps all of it.
            shape.strokeBorder(colors.ring, lineWidth: 2)
                .allowsHitTesting(false)
        }
    }
}

// SwiftUI's multiline `TextField` cannot report IME marked text or tell a
// hardware Return from a software one, so the text area wraps the platform view.

#if canImport(UIKit)
private struct AIETextArea: UIViewRepresentable {
    @Binding var text: String
    let fontSize: CGFloat
    var fontName: String? = nil
    let color: Color
    let maxLines: Int
    let disabled: Bool
    let label: String
    let onSubmit: () -> Void
    let onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> AIETextAreaView {
        let area = AIETextAreaView()
        let view = area.textView
        let inset = AIEInputMetrics.inset
        view.backgroundColor = .clear
        // The vertical inset belongs to `AIETextAreaView`.
        view.textContainerInset = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = false
        view.clipsToBounds = false
        view.keyboardDismissMode = .interactive
        area.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.delegate = context.coordinator
        return area
    }

    func updateUIView(_ area: AIETextAreaView, context: Context) {
        let view = area.textView
        let coordinator = context.coordinator
        coordinator.parent = self
        view.onSubmit = { [weak coordinator] in coordinator?.parent.onSubmit() }

        // Only an outside change replaces the text, so composition is never interrupted.
        let replaced = text != coordinator.syncedText
        if replaced {
            view.text = text
            coordinator.syncedText = text
        }
        if replaced || coordinator.fontSize != fontSize || coordinator.fontName != fontName || coordinator.color != color {
            view.font = fontName.flatMap { UIFont(name: $0, size: fontSize) } ?? .systemFont(ofSize: fontSize)
            view.textColor = UIColor(color)
            view.tintColor = UIColor(color)
            coordinator.fontSize = fontSize
            coordinator.fontName = fontName
            coordinator.color = color
        }
        view.isEditable = !disabled
        view.isSelectable = !disabled
        if disabled && view.isFirstResponder {
            DispatchQueue.main.async { view.resignFirstResponder() }
        }
        view.accessibilityLabel = label
        area.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: AIETextAreaView, context: Context) -> CGSize? {
        let width = AIEInputMetrics.width(proposed: proposal.width, current: uiView.bounds.width)
        let textView = uiView.textView
        let text = textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let content = text + AIEInputMetrics.inset * 2
        let height = AIEInputMetrics.height(
            content: content,
            lineHeight: (textView.font ?? .systemFont(ofSize: fontSize)).lineHeight,
            maxLines: maxLines,
            inset: AIEInputMetrics.inset
        )
        uiView.setScrolls(content.rounded(.up) > height)
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: AIETextArea
        var syncedText = ""
        var fontSize: CGFloat?
        var fontName: String?
        var color: Color?

        init(_ parent: AIETextArea) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            syncedText = textView.text
            parent.text = textView.text
            textView.superview?.invalidateIntrinsicContentSize()
        }

        func textViewDidBeginEditing(_ textView: UITextView) { focusChanged(true) }
        func textViewDidEndEditing(_ textView: UITextView) { focusChanged(false) }

        // Deferred: UIKit can end editing in the middle of a view update.
        private func focusChanged(_ focused: Bool) {
            DispatchQueue.main.async { [weak self] in self?.parent.onFocusChange(focused) }
        }
    }
}

/// Holds the text view inside the field's vertical padding. Text that scrolls is
/// then cut between lines; inside the text view's own insets, half of the next
/// line showed in the padding.
final class AIETextAreaView: UIView {
    let textView = AIEUITextView()
    private var revealsCaret = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        textView.touchOutset = AIEInputMetrics.inset
        addSubview(textView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Not scrollable until it overflows, so drags reach the surrounding scroll view.
    func setScrolls(_ scrolls: Bool) {
        guard textView.isScrollEnabled != scrolls else { return }
        textView.isScrollEnabled = scrolls
        // Selection handles may hang over the edge of text that fits.
        textView.clipsToBounds = scrolls
        revealsCaret = scrolls
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let inset = AIEInputMetrics.inset
        textView.frame = CGRect(
            x: 0, y: inset, width: bounds.width, height: max(0, bounds.height - inset * 2))
        // UIKit does not move to the caret when typed text first overflows.
        if revealsCaret && textView.isFirstResponder {
            textView.layoutIfNeeded()
            textView.scrollRangeToVisible(textView.selectedRange)
        }
        revealsCaret = false
    }
}

final class AIEUITextView: UITextView {
    var onSubmit: () -> Void = {}
    /// How far above and below the text a touch still reaches it.
    var touchOutset: CGFloat = 0

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: 0, dy: -touchOutset).contains(point)
    }

    /// Key commands come from hardware keyboards only, so the software
    /// Return key keeps inserting newlines.
    override var keyCommands: [UIKeyCommand]? {
        guard isEditable else { return super.keyCommands }
        let candidates: [UIKeyModifierFlags] = [[], .shift, .alternate, .command, .control, .numericPad]
        let submits = candidates.filter { flags in
            AIEReturnKey.action(
                isHardwareKeyboard: true,
                shift: flags.contains(.shift),
                option: flags.contains(.alternate),
                hasMarkedText: markedTextRange != nil
            ) == .submit
        }
        let commands = submits.map { flags in
            let command = UIKeyCommand(input: "\r", modifierFlags: flags, action: #selector(submitFromKeyboard))
            command.wantsPriorityOverSystemBehavior = true
            // Holding Return must not send twice.
            if #available(iOS 26.0, *) { command.repeatBehavior = .nonRepeatable }
            return command
        }
        return (super.keyCommands ?? []) + commands
    }

    @objc private func submitFromKeyboard() {
        guard markedTextRange == nil else { return }
        onSubmit()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Growing can leave a stale offset from before the new height applied.
        if !isScrollEnabled && contentOffset != .zero { contentOffset = .zero }
    }
}
#elseif canImport(AppKit)
private struct AIETextArea: NSViewRepresentable {
    @Binding var text: String
    let fontSize: CGFloat
    var fontName: String? = nil
    let color: Color
    let maxLines: Int
    let disabled: Bool
    let label: String
    let onSubmit: () -> Void
    let onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let view = AIENSTextView(frame: .zero)
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.textContainerInset = NSSize(width: AIEInputMetrics.inset, height: AIEInputMetrics.inset)
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.widthTracksTextView = true
        view.isVerticallyResizable = true
        view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        view.delegate = context.coordinator

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = view
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? AIENSTextView else { return }
        let coordinator = context.coordinator
        coordinator.parent = self
        view.onSubmit = { [weak coordinator] in coordinator?.parent.onSubmit() }
        view.onMarkedText = { [weak coordinator, weak view] in
            if let view { coordinator?.sync(view) }
        }
        view.onFocusChange = { [weak coordinator] focused in
            DispatchQueue.main.async { coordinator?.parent.onFocusChange(focused) }
        }

        // Only an outside change replaces the text, so composition is never interrupted.
        let replaced = text != coordinator.syncedText
        if replaced {
            view.string = text
            coordinator.syncedText = text
            // Undo steps refer to ranges of the replaced text.
            coordinator.undoManager.removeAllActions()
        }
        if replaced || coordinator.fontSize != fontSize || coordinator.fontName != fontName || coordinator.color != color {
            view.font = fontName.flatMap { NSFont(name: $0, size: fontSize) } ?? .systemFont(ofSize: fontSize)
            view.textColor = NSColor(color)
            view.insertionPointColor = NSColor(color)
            coordinator.fontSize = fontSize
            coordinator.fontName = fontName
            coordinator.color = color
        }
        view.isEditable = !disabled
        view.isSelectable = !disabled
        if disabled && view.window?.firstResponder === view {
            DispatchQueue.main.async { view.window?.makeFirstResponder(nil) }
        }
        view.setAccessibilityLabel(label)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        let width = AIEInputMetrics.width(proposed: proposal.width, current: nsView.bounds.width)
        let inset = AIEInputMetrics.inset
        let font = fontName.flatMap { NSFont(name: $0, size: fontSize) } ?? NSFont.systemFont(ofSize: fontSize)
        let current = (nsView.documentView as? NSTextView)?.string ?? text
        // A trailing newline (or nothing at all) still occupies a line.
        let measured = current.isEmpty || current.hasSuffix("\n") ? current + " " : current
        let bounds = (measured as NSString).boundingRect(
            with: CGSize(width: width - inset * 2, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        let height = AIEInputMetrics.height(
            content: bounds.height + inset * 2,
            lineHeight: NSLayoutManager().defaultLineHeight(for: font),
            maxLines: maxLines,
            inset: inset
        )
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: AIETextArea
        var syncedText = ""
        var fontSize: CGFloat?
        var fontName: String?
        var color: Color?
        let undoManager = UndoManager()

        init(_ parent: AIETextArea) { self.parent = parent }

        func undoManager(for view: NSTextView) -> UndoManager? { undoManager }

        func textDidChange(_ notification: Notification) {
            if let view = notification.object as? NSTextView { sync(view) }
        }

        func sync(_ view: NSTextView) {
            syncedText = view.string
            parent.text = view.string
        }
    }
}

final class AIENSTextView: NSTextView {
    var onSubmit: () -> Void = {}
    var onMarkedText: () -> Void = {}
    var onFocusChange: (Bool) -> Void = { _ in }

    override func keyDown(with event: NSEvent) {
        // Return and keypad Enter.
        guard isEditable, event.keyCode == 36 || event.keyCode == 76 else {
            return super.keyDown(with: event)
        }
        let action = AIEReturnKey.action(
            isHardwareKeyboard: true,
            shift: event.modifierFlags.contains(.shift),
            option: event.modifierFlags.contains(.option),
            hasMarkedText: hasMarkedText()
        )
        switch action {
        case .submit: if !event.isARepeat { onSubmit() }
        case .newline: insertNewlineIgnoringFieldEditor(nil)
        case .inputMethod: super.keyDown(with: event)
        }
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        onMarkedText()
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { onFocusChange(true) }
        return became
    }

    override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { onFocusChange(false) }
        return resigned
    }
}
#endif
