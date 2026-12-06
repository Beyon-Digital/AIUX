import ExpoModulesCore

/// The AIUX Expo module — one coarse boundary (plan §10, ADR 0002).
///
/// JS-facing surface: session lifecycle (`createSession`/`dispatchBatch`/
/// `serialize`/`restore`/`reset`/`snapshot`) plus the `AIConversation` native
/// view that hosts the SwiftUI renderer and its `AiuxSession` registry.
public class AIUXExpoModule: Module {

    public func definition() -> ModuleDefinition {
        Name("AIUX")

        Function("isNativeReady") { true }

        AsyncFunction("createSession") { (sessionId: String, _: String) in
            await AIUXSessionRegistry.shared.create(sessionId: sessionId)
        }

        AsyncFunction("dispatchBatch") { (sessionId: String, eventsJson: String) in
            let report = try await AIUXSessionRegistry.shared.dispatchBatch(
                sessionId: sessionId, eventsJson: eventsJson
            )
            return [
                "applied": report.applied,
                "duplicatesIgnored": report.duplicatesIgnored,
                "buffered": report.buffered,
            ]
        }

        AsyncFunction("serialize") { (sessionId: String) in
            try await AIUXSessionRegistry.shared.serialize(sessionId: sessionId)
        }

        AsyncFunction("restore") { (serializedJson: String) in
            try await AIUXSessionRegistry.shared.restore(serializedJson: serializedJson)
        }

        AsyncFunction("reset") { (sessionId: String) in
            await AIUXSessionRegistry.shared.reset(sessionId: sessionId)
        }

        AsyncFunction("snapshot") { (sessionId: String) in
            try await AIUXSessionRegistry.shared.snapshotJson(sessionId: sessionId)
        }

        View(AIConversationView.self) {
            Prop("sessionId") { (view: AIConversationView, sessionId: String) in
                view.setSessionId(sessionId)
            }
            Prop("theme") { (view: AIConversationView, theme: String) in
                view.setThemeJson(theme)
            }
            Prop("mode") { (view: AIConversationView, mode: String) in
                view.setMode(mode)
            }
            Prop("showComposer") { (view: AIConversationView, show: Bool) in
                view.setShowComposer(show)
            }
            Prop("composerToolbar") { (view: AIConversationView, toolbar: String) in
                view.setComposerToolbarJson(toolbar)
            }
            Prop("messageActions") { (view: AIConversationView, actions: String?) in
                view.setMessageActionsJson(actions)
            }
            Prop("composerPlaceholder") { (view: AIConversationView, placeholder: String?) in
                view.setComposerPlaceholder(placeholder)
            }
            Prop("defaultDraft") { (view: AIConversationView, draft: String?) in
                view.setDefaultDraft(draft)
            }
            Prop("composerStyle") { (view: AIConversationView, style: String) in
                view.setComposerStyle(style)
            }
            Prop("topInset") { (view: AIConversationView, inset: Double?) in
                view.setTopInset(inset)
            }
            Prop("bottomInset") { (view: AIConversationView, inset: Double?) in
                view.setBottomInset(inset)
            }
            // The SwiftUI conversation has no title bar to hide.
            Prop("showHeader") { (_: AIConversationView, _: Bool) in }
            Events("onAction", "onError", "onSnapshot")
        }
    }
}
