import Foundation

// MARK: - Composer toolbar contract (plan §8, §23)
//
// `AIUXComposerToolbar` customizes the composer controls row: hosts can
// hide the built-in controls (attach / tools / dictate / voice) and append
// custom tools. Every control reports upward as an `AIUXAction` — a custom tool
// emits the `id` it was declared with (`aiux.composer.<name>` by
// convention); the host owns the behavior.
//
// ```swift
// AIConversation(
//     store: store,
//     composerToolbar: AIUXComposerToolbar(
//         dictate: false,
//         extra: [
//             AIUXComposerTool(
//                 id: "aiux.composer.docs",
//                 accessibilityLabel: "Attach docs",
//                 systemImage: "doc.text"
//             ),
//         ]
//     )
// )
// ```

/// One custom control in the composer toolbar.
public struct AIUXComposerTool: Identifiable, Sendable {
    /// Action id emitted on tap (prefix `aiux.composer.` by convention).
    public var id: String
    /// Accessibility label (and the UI-test selector).
    public var accessibilityLabel: String
    /// SF Symbol name rendered inside the control.
    public var systemImage: String

    public init(id: String, accessibilityLabel: String, systemImage: String) {
        self.id = id
        self.accessibilityLabel = accessibilityLabel
        self.systemImage = systemImage
    }
}

/// Which controls render in the composer toolbar, plus custom tools.
public struct AIUXComposerToolbar: Sendable {
    /// Show the `+` attach control (emits `aiux.composer.attach`).
    public var attach: Bool
    /// Show the tools toggle (emits `aiux.composer.tools`). Opt-in — hidden
    /// by default.
    public var tools: Bool
    /// Show the mic (emits `aiux.composer.dictate`).
    public var dictate: Bool
    /// Show the voice-mode control while the draft is empty and no run is
    /// active (emits `aiux.composer.voice`).
    public var voice: Bool
    /// Custom tools appended after the built-ins.
    public var extra: [AIUXComposerTool]

    public init(
        attach: Bool = true,
        tools: Bool = false,
        dictate: Bool = true,
        voice: Bool = true,
        extra: [AIUXComposerTool] = []
    ) {
        self.attach = attach
        self.tools = tools
        self.dictate = dictate
        self.voice = voice
        self.extra = extra
    }

    /// All built-ins shown, no custom tools.
    public static let `default` = AIUXComposerToolbar()
}
