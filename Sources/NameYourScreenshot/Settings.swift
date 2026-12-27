import Foundation

/// Preferences, kept in UserDefaults.
@MainActor
final class Settings {
    private enum Key {
        static let folder = "watchedFolderPath"
        static let paused = "isPaused"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var watchedFolder: URL {
        get {
            if let path = defaults.string(forKey: Key.folder) { return URL(fileURLWithPath: path, isDirectory: true) }
            return Self.systemScreenshotFolder
        }
        set { defaults.set(newValue.path, forKey: Key.folder) }
    }

    var isPaused: Bool {
        get { defaults.bool(forKey: Key.paused) }
        set { defaults.set(newValue, forKey: Key.paused) }
    }

    /// Where macOS saves screenshots: the folder set under ⇧⌘5 › Options, or the Desktop.
    static var systemScreenshotFolder: URL {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop")
        guard let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") else { return desktop }
        let url = URL(fileURLWithPath: (location as NSString).expandingTildeInPath, isDirectory: true)
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue ? url : desktop
    }
}
