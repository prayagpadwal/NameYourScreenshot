import AppKit
import NameYourScreenshotCore
import SwiftUI

/// What the small note under the menu-bar icon shows.
struct PillContent {
    var title: String
    var subtitle: String?
    var thumbnail: URL?
    var actionTitle: String?
    var action: (() -> Void)?
    var progress: Double?
    /// False while something is still happening (a drag hovering, a batch running).
    var hidesAutomatically = true
}

/// The small note under the menu-bar icon: after a rename, while dragging files onto the icon, and during a batch.
@MainActor
final class PillController {
    private static let visibleFor: Duration = .seconds(6)
    private static let size = NSSize(width: 340, height: 56)
    private static let gap: CGFloat = 6
    private static let screenMargin: CGFloat = 12

    /// Where the menu-bar icon is on screen, so the note can sit right under it.
    var anchor: () -> NSRect? = { nil }
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?

    func show(_ record: RenameRecord, undo: @escaping () -> Void) {
        show(PillContent(
            title: "\(record.newName)",
            subtitle: "was \(record.originalName)",
            thumbnail: record.renamedURL,
            actionTitle: "Undo",
            action: undo
        ))
    }

    func show(_ content: PillContent) {
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.contentView = NSHostingView(rootView: PillView(content: content))
        position(panel)
        panel.orderFrontRegardless()

        hideTask?.cancel()
        guard content.hidesAutomatically else { return }
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: Self.visibleFor)
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }

    func hide() {
        hideTask?.cancel()
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered, defer: true
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        // Never get in the way of a drag that's heading for the icon.
        panel.ignoresMouseEvents = false
        return panel
    }

    /// Centered under the icon when we know where it is, else in the top-right corner, always on screen.
    private func position(_ panel: NSPanel) {
        let iconFrame = anchor()
        let screen = iconFrame.flatMap { frame in NSScreen.screens.first { $0.frame.intersects(frame) } } ?? NSScreen.main
        guard let screen else { return }
        let visible = screen.visibleFrame
        let preferredX = iconFrame.map { $0.midX - Self.size.width / 2 } ?? visible.maxX - Self.size.width - Self.screenMargin
        let x = min(max(preferredX, visible.minX + Self.screenMargin), visible.maxX - Self.size.width - Self.screenMargin)
        let y = visible.maxY - Self.size.height - Self.gap
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: Self.size), display: true)
    }
}

private struct PillView: View {
    let content: PillContent

    var body: some View {
        HStack(spacing: 10) {
            thumbnail
            VStack(alignment: .leading, spacing: 2) {
                Text(content.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let progress = content.progress {
                    ProgressView(value: progress).controlSize(.small)
                } else if let subtitle = content.subtitle {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 4)
            if let title = content.actionTitle, let action = content.action {
                Button(title, action: action)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder private var thumbnail: some View {
        if let url = content.thumbnail, let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 44, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        } else {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 20))
                .frame(width: 44, height: 34)
        }
    }
}
