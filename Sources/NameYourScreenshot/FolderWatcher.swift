import CoreServices
import Foundation

/// Watches one folder (not its subfolders) for files that appear in it, using FSEvents.
/// macOS saves a screenshot as a hidden ".Screenshot…" file and then renames it into place, so both
/// "created" and "renamed" events count.
final class FolderWatcher: @unchecked Sendable {
    private static let latency: CFTimeInterval = 0.3

    let folder: URL
    private let onFiles: @Sendable ([URL]) -> Void
    private let queue = DispatchQueue(label: "app.nameyourscreenshot.watcher")
    private var stream: FSEventStreamRef?

    init(folder: URL, onFiles: @escaping @Sendable ([URL]) -> Void) {
        self.folder = folder.standardizedFileURL
        self.onFiles = onFiles
    }

    deinit { stop() }

    /// Returns false when macOS refuses to watch the folder.
    @discardableResult
    func start() -> Bool {
        guard stream == nil else { return true }
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        let flags = UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer)
        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault, Self.callback, &context,
            [folder.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            Self.latency, flags
        ) else { return false }

        FSEventStreamSetDispatchQueue(stream, queue)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return false
        }
        self.stream = stream
        return true
    }

    func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    private static let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
        guard let info else { return }
        let watcher = Unmanaged<FolderWatcher>.fromOpaque(info).takeUnretainedValue()
        guard let paths = unsafeBitCast(paths, to: NSArray.self) as? [String] else { return }

        let interesting = UInt32(kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed)
        let isFile = UInt32(kFSEventStreamEventFlagItemIsFile)
        let urls = (0..<count).compactMap { index -> URL? in
            let flag = flags[index]
            guard flag & interesting != 0, flag & isFile != 0 else { return nil }
            let url = URL(fileURLWithPath: paths[index]).standardizedFileURL
            // Only files directly in the folder, and only ones that are still there (renames report the old path too).
            guard url.deletingLastPathComponent().path == watcher.folder.path,
                  FileManager.default.fileExists(atPath: url.path)
            else { return nil }
            return url
        }
        if !urls.isEmpty { watcher.onFiles(Array(Set(urls))) }
    }
}
