import Foundation

/// The file's original name, kept as a small hidden extended attribute on the file itself.
/// It travels with the file, so undo always works, and its presence means "already handled: leave it alone".
public enum OriginalNameTag {
    public static let attributeName = "app.nameyourscreenshot.original-name"

    public enum TagError: Error, LocalizedError {
        case writeFailed(path: String, errno: Int32)

        public var errorDescription: String? {
            switch self {
            case let .writeFailed(path, code):
                "Couldn't save the original name on \(path): \(String(cString: strerror(code)))"
            }
        }
    }

    public static func read(_ url: URL) -> String? {
        url.withUnsafeFileSystemRepresentation { path -> String? in
            guard let path else { return nil }
            let size = getxattr(path, attributeName, nil, 0, 0, XATTR_NOFOLLOW)
            guard size > 0 else { return nil }
            var buffer = [UInt8](repeating: 0, count: size)
            let read = getxattr(path, attributeName, &buffer, size, 0, XATTR_NOFOLLOW)
            guard read == size else { return nil }
            return String(bytes: buffer, encoding: .utf8)
        }
    }

    public static func write(_ name: String, to url: URL) throws {
        let data = Array(name.utf8)
        let result = url.withUnsafeFileSystemRepresentation { path -> Int32 in
            guard let path else { return -1 }
            return setxattr(path, attributeName, data, data.count, 0, XATTR_NOFOLLOW)
        }
        guard result == 0 else { throw TagError.writeFailed(path: url.path, errno: errno) }
    }
}
