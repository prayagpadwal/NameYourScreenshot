import AppKit
import CoreGraphics

/// Finds where the front app's main window is on screen. macOS shares window positions with any app,
/// without screen-recording permission (only window titles need it, and those aren't used).
enum WindowLocator {
    /// Smaller windows (toolbars, palettes, the tab strip's own sliver) aren't the focus.
    private static let minimumSide: CGFloat = 200

    /// The window's frame in global points, top-left origin, or nil if there's no suitable window.
    static func frontWindowFrame(of app: NSRunningApplication?) -> CGRect? {
        guard let pid = app?.processIdentifier,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }

        // The list runs front to back, so the first big normal window of the app is its front window.
        for window in windows {
            guard (window[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let boundsInfo = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo),
                  bounds.width >= minimumSide, bounds.height >= minimumSide
            else { continue }
            return bounds
        }
        return nil
    }
}
