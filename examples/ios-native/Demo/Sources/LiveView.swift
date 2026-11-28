import AIUXElements
import AIUXExampleApp
import AIUXSwiftUI
import SwiftUI

/// The session-driven conversation, playing the script through the Rust core.
struct LiveView: View {
    @ObservedObject var player: ScriptPlayer

    @AppStorage(DemoSetting.motion) private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            AIConversation(
                store: player.store,
                mode: .fullscreen,
                composerPlaceholder: "Message the demo agent"
            )
            // A restart starts with an empty composer and fresh scroll state.
            .id(ObjectIdentifier(player.store))
            .onAIUXAction { player.handle($0) }
            .overlay(alignment: .top) { readout }
            .animation(motion && !reduceMotion ? .easeOut(duration: 0.16) : nil, value: player.notice)
            .navigationTitle(player.script.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Restart demo", systemImage: "arrow.counterclockwise") {
                        player.restart()
                    }
                }
            }
        }
    }

    @ViewBuilder private var readout: some View {
        if let notice = player.notice {
            NoticeView(text: notice.text)
                .transition(.opacity)
                .task(id: notice.id) {
                    AccessibilityNotification.Announcement(notice.text).post()
                    try? await Task.sleep(for: .seconds(4))
                    if !Task.isCancelled { player.dismissNotice(notice.id) }
                }
        }
    }
}

/// What the host just received, over the top of the conversation.
private struct NoticeView: View {
    let text: String

    @AIEColors private var colors

    var body: some View {
        Text(text)
            .aieText(.xs, monospaced: true)
            .foregroundStyle(colors.popoverForeground)
            .lineLimit(3)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AIESpace.s3)
            .background(colors.popover, in: shape)
            .overlay(shape.stroke(colors.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
            .frame(maxWidth: AIESize.column)
            .padding(.horizontal, AIESpace.s4)
            .padding(.top, AIESpace.s2)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 8) }
}
