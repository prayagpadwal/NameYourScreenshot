import NameYourScreenshotCore
import SwiftUI

/// What opens from the menu-bar icon: status, recent renames with Undo, and the few controls.
struct MenuView: View {
    @Bindable var model: AppModel
    private static let recentCount = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let error = model.lastError { errorBanner(error) }
            Divider()
            tidyUp
            Divider()
            recentRenames
            Divider()
            controls
        }
        .padding(12)
        .frame(width: 340)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("NameYourScreenshot").font(.headline)
            Text(model.isPaused ? "Paused: new screenshots keep their names" : "Watching \(model.folder.lastPathComponent)")
                .font(.subheadline)
                .foregroundStyle(model.isPaused ? .orange : .secondary)
            Text(model.namer.modelStatus).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).font(.caption).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button { model.clearError() } label: { Image(systemName: "xmark") }.buttonStyle(.borderless)
        }
    }

    @ViewBuilder private var tidyUp: some View {
        if let progress = model.tidyProgress {
            ProgressView(value: Double(progress.done), total: Double(progress.total)) {
                Text("Naming \(progress.done) of \(progress.total)…").font(.caption)
            }
        } else {
            HStack {
                Button("Tidy Up \(model.folder.lastPathComponent)…") { model.tidyUp() }
                    .help("Name the screenshots that were already in this folder")
                if model.history.latestBatchID != nil {
                    Button("Undo Last Batch") { model.undoLatestTidyUp() }
                }
            }
        }
    }

    @ViewBuilder private var recentRenames: some View {
        Text("Recent").font(.caption).foregroundStyle(.secondary)
        if model.history.records.isEmpty {
            Text("Take a screenshot (⇧⌘3, 4 or 5), or drag images onto the menu-bar icon, and they'll get names here.")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else {
            ForEach(model.history.records.prefix(Self.recentCount)) { record in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(record.newName).lineLimit(1).truncationMode(.middle)
                        Text(record.originalName).font(.caption2).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Button { model.renameAgain(record) } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless)
                        .help("Name it again")
                    Button { model.reveal(record) } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(.borderless)
                        .help("Show in Finder")
                    Button("Undo") { model.undo(record) }.controlSize(.small)
                }
            }
        }
    }

    private var controls: some View {
        HStack {
            Button(model.isPaused ? "Resume" : "Pause") { model.togglePause() }
            Button("Change Folder…") { model.chooseFolder() }
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .controlSize(.small)
    }
}
