import Foundation

/// Decides which files to rename: images macOS marked as screenshots, that haven't been handled yet.
public enum ScreenshotDetector {
    /// macOS's screenshot tool sets this on every screenshot it saves (a binary plist holding `true`).
    public static let screenCaptureAttribute = "com.apple.metadata:kMDItemIsScreenCapture"
    public static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "webp"]

    public static func isScreenshot(_ url: URL) -> Bool {
        guard let data = readAttribute(screenCaptureAttribute, of: url),
              let value = try? PropertyListSerialization.propertyList(from: data, format: nil)
        else { return false }
        return (value as? Bool) ?? ((value as? NSNumber)?.boolValue ?? false)
    }

    /// A visible image file that this app hasn't renamed (or been told to leave alone) before.
    public static func isRenameCandidate(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        guard !name.hasPrefix("."),
              imageExtensions.contains(url.pathExtension.lowercased()),
              OriginalNameTag.read(url) == nil
        else { return false }
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
        return values?.isRegularFile ?? false
    }

    /// "display", "window" or "selection", as macOS's screenshot tool records it.
    public static let captureTypeAttribute = "com.apple.metadata:kMDItemScreenCaptureType"

    public static func captureKind(of url: URL) -> CaptureKind {
        guard let data = readAttribute(captureTypeAttribute, of: url),
              let value = try? PropertyListSerialization.propertyList(from: data, format: nil) as? String
        else { return .unknown }
        return CaptureKind(rawValue: value) ?? .unknown
    }

    /// Where on screen the screenshot was taken, in global points with the origin at the top left.
    public static let captureRectAttribute = "com.apple.metadata:kMDItemScreenCaptureGlobalRect"

    public static func captureRect(of url: URL) -> CGRect? {
        guard let data = readAttribute(captureRectAttribute, of: url),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [NSNumber],
              values.count == 4
        else { return nil }
        let rect = CGRect(x: values[0].doubleValue, y: values[1].doubleValue, width: values[2].doubleValue, height: values[3].doubleValue)
        return rect.width > 0 && rect.height > 0 ? rect : nil
    }

    /// Screenshots in a folder that haven't been named (or undone) yet, oldest first. Not recursive.
    public static func untouchedScreenshots(in folder: URL) throws -> [URL] {
        let keys: [URLResourceKey] = [.creationDateKey, .isRegularFileKey]
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
        let created: (URL) -> Date = { (try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast }
        return files
            .filter { isRenameCandidate($0) && isScreenshot($0) }
            .sorted { created($0) < created($1) }
    }

    private static func readAttribute(_ attribute: String, of url: URL) -> Data? {
        url.withUnsafeFileSystemRepresentation { path -> Data? in
            guard let path else { return nil }
            let size = getxattr(path, attribute, nil, 0, 0, XATTR_NOFOLLOW)
            guard size > 0 else { return nil }
            var buffer = [UInt8](repeating: 0, count: size)
            guard getxattr(path, attribute, &buffer, size, 0, XATTR_NOFOLLOW) == size else { return nil }
            return Data(buffer)
        }
    }
}
