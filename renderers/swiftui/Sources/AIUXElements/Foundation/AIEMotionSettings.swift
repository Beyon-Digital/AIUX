import SwiftUI

/// How long collapsibles take to open and close, in seconds. Zero is instant.
///
///     ContentView().aieMotion(.none)
///     ContentView().aieMotion(AIEMotionSettings(collapseOpen: 0.3, collapseClose: 0.2))
public struct AIEMotionSettings: Equatable, Sendable {
    public var collapseOpen: Double
    public var collapseClose: Double

    public init(
        collapseOpen: Double = AIEMotion.collapseOpen,
        collapseClose: Double = AIEMotion.collapseClose
    ) {
        self.collapseOpen = collapseOpen
        self.collapseClose = collapseClose
    }

    public static let `default` = AIEMotionSettings()
    /// Everything opens and closes at once, with no height animation or fade.
    public static let none = AIEMotionSettings(collapseOpen: 0, collapseClose: 0)

    /// The system's reduce motion setting turns motion off.
    func resolved(reduceMotion: Bool) -> AIEMotionSettings {
        reduceMotion ? .none : self
    }

    /// The ease-out for opening or closing, or nil when that change is instant.
    func animation(opening: Bool) -> Animation? {
        let duration = opening ? collapseOpen : collapseClose
        return duration > 0 ? .easeOut(duration: duration) : nil
    }
}

private struct AIEMotionSettingsKey: EnvironmentKey {
    static let defaultValue = AIEMotionSettings.default
}

public extension EnvironmentValues {
    var aieMotion: AIEMotionSettings {
        get { self[AIEMotionSettingsKey.self] }
        set { self[AIEMotionSettingsKey.self] = newValue }
    }
}

public extension View {
    /// Sets the collapsible motion for this view and its children. The system's
    /// reduce motion setting still wins.
    func aieMotion(_ motion: AIEMotionSettings) -> some View {
        environment(\.aieMotion, motion)
    }
}

/// The motion to use here: `@AIECollapseMotion private var motion`.
@propertyWrapper
struct AIECollapseMotion: DynamicProperty {
    @Environment(\.aieMotion) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var wrappedValue: AIEMotionSettings { settings.resolved(reduceMotion: reduceMotion) }
}
