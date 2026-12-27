import AppKit
import NameYourScreenshotCore
import SwiftUI

/// The menu-bar icon. Clicking it opens the menu; dragging images or folders onto it names them in place.
/// (SwiftUI's MenuBarExtra can't accept drops, so this uses NSStatusItem directly.)
@MainActor
final class StatusItemController: NSObject {
    private let model: AppModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()

    init(model: AppModel) {
        self.model = model
        super.init()

        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuView(model: model))

        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePopover)
        updateIcon()

        let dropView = DropTargetView(frame: button.bounds)
        dropView.autoresizingMask = [.width, .height]
        dropView.onHover = { [weak self] urls in self?.dragHovering(urls) ?? false }
        dropView.onExit = { [weak self] in self?.model.dragEnded() }
        dropView.onDrop = { [weak self] urls in self?.model.nameDroppedFiles(urls) ?? false }
        button.addSubview(dropView)

        model.iconFrame = { [weak button] in
            guard let button, let window = button.window else { return nil }
            return window.convertToScreen(button.convert(button.bounds, to: nil))
        }
        observePause()
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func dragHovering(_ urls: [URL]) -> Bool {
        if popover.isShown { popover.performClose(nil) }
        return model.dragHovering(urls)
    }

    private func updateIcon() {
        let symbol = model.isPaused ? "text.viewfinder" : "sparkles.rectangle.stack"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "NameYourScreenshot")
        image?.isTemplate = true
        statusItem.button?.image = image
    }

    /// Swap the icon when pausing or resuming.
    private func observePause() {
        withObservationTracking {
            _ = model.isPaused
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.updateIcon()
                self?.observePause()
            }
        }
    }
}

/// A transparent view over the status item's button that accepts dragged files.
private final class DropTargetView: NSView {
    var onHover: (([URL]) -> Bool)?
    var onExit: (() -> Void)?
    var onDrop: (([URL]) -> Bool)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { nil }

    // Clicks go to the button underneath; only drags stop here.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        (onHover?(fileURLs(sender)) ?? false) ? .generic : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        (onHover?(fileURLs(sender)) ?? false) ? .generic : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onExit?()
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDrop?(fileURLs(sender)) ?? false
    }

    private func fileURLs(_ sender: NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        return sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
    }
}
