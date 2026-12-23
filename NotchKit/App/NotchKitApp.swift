import SwiftUI

struct NotchKitApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // LSUIElement app -- no visible windows from the Scene system.
        // The overlay window is created manually by AppDelegate.
        Settings {
            EmptyView()
        }
    }
}
