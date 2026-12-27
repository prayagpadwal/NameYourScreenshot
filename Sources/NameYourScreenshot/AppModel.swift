import AppKit
import NameYourScreenshotCore
import Observation

/// The app's state and the pipeline: new file → is it a fresh screenshot? → read it → name it → rename → show the pill.
@MainActor
@Observable
final class AppModel {
    /// A screenshot older than this when it shows up was moved in, not just taken: leave it alone.
    private static let freshnessWindow: TimeInterval = 120
    /// macOS writes the "this is a screenshot" mark just after the file appears; give it a moment.
    private static let markRetryDelays: [Duration] = [.milliseconds(300), .milliseconds(700), .milliseconds(1500)]
    private static let ignoredFrontApps: Set<String> = ["screencaptureui", "Screenshot", "NameYourScreenshot"]

    private(set) var history: RenameHistory
    private(set) var folder: URL
    private(set) var isPaused: Bool
    private(set) var lastError: String?
    private(set) var inFlight: Set<URL> = []
    let namer = ScreenshotNamer()

    private let settings: Settings
    private let historyStore = RenameHistoryStore.defaultStore()
    private var watcher: FolderWatcher?
    private let pill = PillController()
    /// Where the menu-bar icon is on screen; set by the status item.
    @ObservationIgnored var iconFrame: () -> NSRect? = { nil }

    init(settings: Settings = Settings()) {
        self.settings = settings
        self.folder = settings.watchedFolder
        self.isPaused = settings.isPaused
        do {
            history = try historyStore.load()
        } catch {
            history = RenameHistory()
            lastError = "Couldn't read the rename history, so it starts fresh: \(error.localizedDescription)"
        }
        pill.anchor = { [weak self] in self?.iconFrame() }
        startWatching()
    }

    // MARK: Folder and pausing

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.prompt = "Watch This Folder"
        panel.message = "Pick the folder your screenshots are saved to."
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        folder = url
        settings.watchedFolder = url
        startWatching()
    }

    func togglePause() {
        isPaused.toggle()
        settings.isPaused = isPaused
    }

    private func startWatching() {
        watcher?.stop()
        let watcher = FolderWatcher(folder: folder) { [weak self] urls in
            Task { @MainActor in self?.handle(urls) }
        }
        lastError = watcher.start() ? nil : "Couldn't watch \(folder.path). Pick the folder again from the menu."
        self.watcher = watcher
    }

    // MARK: Pipeline

    private func handle(_ urls: [URL]) {
        guard !isPaused else { return }
        let frontApp = NSWorkspace.shared.frontmostApplication
        let isIgnored = frontApp?.localizedName.map(Self.ignoredFrontApps.contains) ?? true
        let appName = isIgnored ? nil : frontApp?.localizedName
        let frontWindow = isIgnored ? nil : WindowLocator.frontWindowFrame(of: frontApp)
        for url in urls where !inFlight.contains(url) && isFresh(url) {
            inFlight.insert(url)
            Task { await process(url, appName: appName, frontWindow: frontWindow) }
        }
    }

    private func process(_ url: URL, appName: String?, frontWindow: CGRect?) async {
        defer { inFlight.remove(url) }
        guard await waitForScreenshotMark(url), ScreenshotDetector.isRenameCandidate(url) else { return }

        do {
            let record = try await name(url, appName: appName, frontWindow: frontWindow, batchID: nil)
            remember(history.adding(record))
            pill.show(record) { [weak self] in self?.undo(record) }
        } catch {
            lastError = "Couldn't rename \(url.lastPathComponent): \(error.localizedDescription)"
        }
    }

    /// Reads, names and renames one file. Throws if it can't be read or renamed.
    private func name(_ url: URL, appName: String?, frontWindow: CGRect?, batchID: UUID?) async throws -> RenameRecord {
        let context = try await Task.detached(priority: .userInitiated) {
            try ScreenshotReader.context(for: url, appName: appName, frontWindow: frontWindow)
        }.value
        let (name, _) = await namer.name(for: context)
        return try FileRenamer.rename(url, to: name, batchID: batchID)
    }

    // MARK: Tidy Up: name the screenshots that were already there

    private(set) var tidyProgress: (done: Int, total: Int)?

    // MARK: Drag and drop onto the menu-bar icon

    /// A drag is over the icon: say what a drop would do. Returns whether there's anything to name.
    func dragHovering(_ urls: [URL]) -> Bool {
        let count = DroppedFiles.images(from: urls).count
        guard tidyProgress == nil else {
            pill.show(PillContent(title: "Still naming the last batch…", hidesAutomatically: false))
            return false
        }
        guard count > 0 else {
            pill.show(PillContent(title: "No images to name", subtitle: "Drop PNG, JPEG, HEIC… files or folders of them", hidesAutomatically: false))
            return false
        }
        pill.show(PillContent(
            title: "Drop to name \(count) image\(count == 1 ? "" : "s")",
            subtitle: "They're renamed where they are. Nothing is copied or moved.",
            hidesAutomatically: false
        ))
        return true
    }

    func dragEnded() {
        if tidyProgress == nil { pill.hide() }
    }

    /// Files were dropped on the icon: name every image right where it is, as one undoable batch.
    func nameDroppedFiles(_ urls: [URL]) -> Bool {
        let files = DroppedFiles.images(from: urls)
        guard tidyProgress == nil, !files.isEmpty else {
            pill.hide()
            return false
        }
        runBatch(files, label: "Naming")
        return true
    }

    func tidyUp() {
        guard tidyProgress == nil else { return }
        let files: [URL]
        do {
            files = try ScreenshotDetector.untouchedScreenshots(in: folder)
        } catch {
            lastError = "Couldn't look through \(folder.lastPathComponent): \(error.localizedDescription)"
            return
        }
        guard !files.isEmpty else {
            lastError = "No unnamed screenshots in \(folder.lastPathComponent)."
            return
        }
        guard confirmTidyUp(count: files.count) else { return }
        runBatch(files, label: "Tidying up")
    }

    /// Names files one after another as one batch, with progress under the icon and a single Undo at the end.
    private func runBatch(_ files: [URL], label: String) {
        let batchID = UUID()
        let total = files.count
        tidyProgress = (0, total)
        pill.show(PillContent(title: "\(label) 1 of \(total)…", progress: 0, hidesAutomatically: false))
        Task {
            var renamed = 0
            var failures: [String] = []
            for (index, url) in files.enumerated() {
                do {
                    // Which app or window was in front when these were taken is unknown.
                    let record = try await name(url, appName: nil, frontWindow: nil, batchID: batchID)
                    remember(history.adding(record))
                    renamed += 1
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
                tidyProgress = (index + 1, total)
                let next = min(index + 2, total)
                pill.show(PillContent(
                    title: index + 1 < total ? "\(label) \(next) of \(total)…" : "Finishing…",
                    progress: Double(index + 1) / Double(total),
                    hidesAutomatically: false
                ))
            }
            tidyProgress = nil
            finishBatch(batchID: batchID, renamed: renamed, failures: failures)
        }
    }

    private func finishBatch(batchID: UUID, renamed: Int, failures: [String]) {
        if !failures.isEmpty {
            lastError = "Couldn't rename \(failures.count) file\(failures.count == 1 ? "" : "s"): \(failures.prefix(3).joined(separator: "; "))"
        }
        guard renamed > 0 else {
            pill.show(PillContent(title: "Nothing was renamed", subtitle: failures.first))
            return
        }
        pill.show(PillContent(
            title: "Named \(renamed) image\(renamed == 1 ? "" : "s")",
            subtitle: failures.isEmpty ? "Undo puts every name back" : "\(failures.count) couldn't be renamed: see the menu",
            actionTitle: "Undo",
            action: { [weak self] in self?.undoBatch(batchID) }
        ))
    }

    func undoLatestTidyUp() {
        guard let batchID = history.latestBatchID else { return }
        undoBatch(batchID)
    }

    private func undoBatch(_ batchID: UUID) {
        let records = history.records(inBatch: batchID)
        let failures = records.filter { (try? FileRenamer.undo($0)) == nil }.count
        remember(history.removing(batch: batchID))
        pill.hide()
        if failures > 0 { lastError = "\(failures) files from that batch had moved or been deleted, so they kept their names." }
    }

    private func confirmTidyUp(count: Int) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Name \(count) screenshot\(count == 1 ? "" : "s") in \(folder.lastPathComponent)?"
        alert.informativeText = "Each one gets a name from what's in it. You can undo the whole batch from the menu."
        alert.addButton(withTitle: "Name Them")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    /// Names a file again with the current naming, keeping its very first name for undo.
    func renameAgain(_ record: RenameRecord) {
        Task {
            do {
                let newRecord = try await name(record.renamedURL, appName: nil, frontWindow: nil, batchID: record.batchID)
                remember(history.removing(id: record.id).adding(newRecord))
                pill.show(newRecord) { [weak self] in self?.undo(newRecord) }
            } catch {
                lastError = "Couldn't rename \(record.newName) again: \(error.localizedDescription)"
            }
        }
    }

    private func waitForScreenshotMark(_ url: URL) async -> Bool {
        for delay in Self.markRetryDelays {
            try? await Task.sleep(for: delay)
            guard FileManager.default.fileExists(atPath: url.path) else { return false }
            if ScreenshotDetector.isScreenshot(url) { return true }
        }
        return false
    }

    private func isFresh(_ url: URL) -> Bool {
        guard let created = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate else { return false }
        return Date().timeIntervalSince(created) < Self.freshnessWindow
    }

    // MARK: Undo and history

    func undo(_ record: RenameRecord) {
        do {
            try FileRenamer.undo(record)
            remember(history.removing(id: record.id))
            pill.hide()
        } catch {
            lastError = error.localizedDescription
            remember(history.removing(id: record.id))
        }
    }

    func reveal(_ record: RenameRecord) {
        NSWorkspace.shared.activateFileViewerSelecting([record.renamedURL])
    }

    func clearError() { lastError = nil }

    private func remember(_ newHistory: RenameHistory) {
        history = newHistory
        do {
            try historyStore.save(newHistory)
        } catch {
            lastError = "Couldn't save the rename history: \(error.localizedDescription)"
        }
    }
}
