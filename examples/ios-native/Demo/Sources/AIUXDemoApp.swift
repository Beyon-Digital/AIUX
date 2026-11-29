import AIUXElements
import AIUXExampleApp
import AIUXSwiftUI
import SwiftUI

/// The demo app: the live script, every element, and the display settings.
/// Launch arguments: `-tab live|elements|settings`, `-autoplay 1` (sends the
/// first suggestion), `-appearance system|light|dark`, `-motion 0|1`,
/// `-composerStyle automatic|solid`.
@main
struct AIUXDemoApp: App {
    @StateObject private var player: ScriptPlayer
    private let scriptProblem: String?

    init() {
        let loaded = DemoScript.bundled()
        scriptProblem = loaded.problem
        _player = StateObject(wrappedValue: ScriptPlayer(script: loaded.script))
    }

    var body: some Scene {
        WindowGroup {
            DemoRootView(player: player, scriptProblem: scriptProblem)
        }
    }
}

enum DemoTab: String {
    case live, elements, settings
}

enum DemoAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }
    var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Keys shared by `@AppStorage` and the launch arguments.
enum DemoSetting {
    static let appearance = "appearance"
    static let motion = "motion"
    static let composerStyle = "composerStyle"
}

private struct DemoRootView: View {
    @ObservedObject var player: ScriptPlayer
    let scriptProblem: String?

    @State private var tab = UserDefaults.standard.string(forKey: "tab").flatMap(DemoTab.init) ?? .live
    @State private var autoplayed = false

    @AppStorage(DemoSetting.appearance) private var appearance = DemoAppearance.system
    @AppStorage(DemoSetting.motion) private var motion = true
    @AppStorage(DemoSetting.composerStyle) private var composerStyle = "automatic"

    /// The library's foreground, resolved by UIKit so that system controls
    /// follow an appearance change made while they are on screen.
    private static let tint = Color(UIColor { traits in
        UIColor((traits.userInterfaceStyle == .dark ? AIEPalette.dark : AIEPalette.light).foreground)
    })

    var body: some View {
        TabView(selection: $tab) {
            Tab("Live", systemImage: "bubble.left.and.bubble.right", value: DemoTab.live) {
                LiveView(player: player)
            }
            Tab("Elements", systemImage: "square.grid.2x2", value: DemoTab.elements) {
                GalleryRootView(launch: GalleryLaunch(), ownsAppearance: false)
            }
            Tab("Settings", systemImage: "gearshape", value: DemoTab.settings) {
                SettingsView()
            }
        }
        // One accent: the library's own, instead of the system blue.
        .tint(Self.tint)
        .preferredColorScheme(appearance.colorScheme)
        .aiuxTheme(.default)
        .aieMotion(motion ? .default : .none)
        .aieComposerStyle(composerStyle == "solid" ? .solid : .automatic)
        .task {
            player.start()
            if let scriptProblem { player.show(scriptProblem) }
            guard !autoplayed, UserDefaults.standard.bool(forKey: "autoplay") else { return }
            autoplayed = true
            await player.settle()
            player.sendFirstSuggestion()
        }
    }
}
