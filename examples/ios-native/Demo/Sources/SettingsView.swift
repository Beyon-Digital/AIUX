import AIUXElements
import SwiftUI

/// How the demo is drawn. Applies to every tab.
struct SettingsView: View {
    @AppStorage(DemoSetting.appearance) private var appearance = DemoAppearance.system
    @AppStorage(DemoSetting.motion) private var motion = true
    @AppStorage(DemoSetting.composerStyle) private var composerStyle = "automatic"
    @AIEColors private var colors

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(DemoAppearance.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Section {
                    Toggle("Motion", isOn: $motion)
                        // The foreground tint would hide the switch's thumb in dark mode.
                        .tint(colors.success)
                }
                Section {
                    Picker("Composer glass", selection: $composerStyle) {
                        Text("Automatic").tag("automatic")
                        Text("Solid").tag("solid")
                    }
                } footer: {
                    if !glassAvailable {
                        Text("Glass needs iOS 26 or later. This device draws the solid composer.")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var glassAvailable: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }
}
