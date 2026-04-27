import SwiftUI

@main
struct WatchtowerApp: App {
    @NSApplicationDelegateAdaptor(WatchtowerAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            WatchtowerSettingsView()
        }
    }
}
