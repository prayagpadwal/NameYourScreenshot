import Foundation

/// Works out which images a drag-and-drop means: dropped images, plus the images directly inside dropped folders.
public enum DroppedFiles {
    public static func images(from urls: [URL]) -> [URL] {
        var seen = Set<String>()
        return urls
            .flatMap(expand)
            .filter { url in
                !url.lastPathComponent.hasPrefix(".")
                    && ScreenshotDetector.imageExtensions.contains(url.pathExtension.lowercased())
                    && isRegularFile(url)
            }
            .map(\.standardizedFileURL)
            .filter { seen.insert($0.path).inserted }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    private static func expand(_ url: URL) -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return [] }
        guard isDirectory.boolValue else { return [url] }
        let contents = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]
        )
        return contents ?? []
    }

    private static func isRegularFile(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
    }
}
