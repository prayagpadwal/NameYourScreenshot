import AppKit
import SwiftUI

@main
struct NameYourScreenshotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Everything lives in the menu-bar icon (see StatusItemController); there are no windows.
        SwiftUI.Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: StatusItemController?
    private var model: AppModel?
    /// Files handed over before launch finished ("Open With" on a closed app).
    private var pendingFiles: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A menu-bar app: no Dock icon, even when run straight from `swift run`.
        NSApp.setActivationPolicy(.accessory)
        let model = AppModel()
        self.model = model
        statusItem = StatusItemController(model: model)
        if !pendingFiles.isEmpty {
            _ = model.nameDroppedFiles(pendingFiles)
            pendingFiles = []
        }
    }

    /// "Open With NameYourScreenshot" in Finder, or images dropped on the app's icon: same as dropping them on the menu-bar icon.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let model else {
            pendingFiles += urls
            return
        }
        _ = model.nameDroppedFiles(urls)
    }
}
