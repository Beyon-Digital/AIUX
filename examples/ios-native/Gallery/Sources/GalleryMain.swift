import SwiftUI

/// Every element with its fixture cases. Launch arguments:
/// `-element <id> -theme dark|light -case "<case name>"`
@main
struct AIUXGalleryApp: App {
    var body: some Scene {
        WindowGroup {
            GalleryRootView(launch: GalleryLaunch())
        }
    }
}
