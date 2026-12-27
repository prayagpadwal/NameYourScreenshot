import Foundation

/// One rename, enough to undo it later.
public struct RenameRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let originalURL: URL
    public let renamedURL: URL
    public let date: Date
    /// Set when the rename was part of a Tidy Up, so the whole batch can be undone together.
    public let batchID: UUID?

    public init(id: UUID = UUID(), originalURL: URL, renamedURL: URL, date: Date = Date(), batchID: UUID? = nil) {
        self.id = id
        self.originalURL = originalURL
        self.renamedURL = renamedURL
        self.date = date
        self.batchID = batchID
    }

    public var newName: String { renamedURL.deletingPathExtension().lastPathComponent }
    public var originalName: String { originalURL.lastPathComponent }
}

/// Renames files in place. A rename on the same volume never touches the file's dates or contents.
public enum FileRenamer {
    public enum RenameError: Error, LocalizedError, Equatable {
        case unusableName(String)
        case missingFile(String)

        public var errorDescription: String? {
            switch self {
            case let .unusableName(name): "“\(name)” can't be used as a file name."
            case let .missingFile(path): "The file at \(path) isn't there any more."
            }
        }
    }

    public static func rename(_ url: URL, to proposedName: String, batchID: UUID? = nil, fileManager: FileManager = .default) throws -> RenameRecord {
        guard let name = NameSanitizer.sanitize(proposedName) else { throw RenameError.unusableName(proposedName) }
        guard fileManager.fileExists(atPath: url.path) else { throw RenameError.missingFile(url.path) }

        // Keep the very first original name if the file was renamed before.
        let originalName = OriginalNameTag.read(url) ?? url.lastPathComponent
        try OriginalNameTag.write(originalName, to: url)

        let directory = url.deletingLastPathComponent()
        let destination = UniqueFileName.url(base: name, pathExtension: url.pathExtension, in: directory, ignoring: url, fileManager: fileManager)
        if destination.path != url.path {
            try fileManager.moveItem(at: url, to: destination)
        }
        return RenameRecord(originalURL: directory.appendingPathComponent(originalName), renamedURL: destination, batchID: batchID)
    }

    /// Puts the original name back. The tag stays, so the file won't be renamed automatically again.
    @discardableResult
    public static func undo(_ record: RenameRecord, fileManager: FileManager = .default) throws -> URL {
        let current = record.renamedURL
        guard fileManager.fileExists(atPath: current.path) else { throw RenameError.missingFile(current.path) }

        let original = record.originalURL
        let destination = UniqueFileName.url(
            base: original.deletingPathExtension().lastPathComponent,
            pathExtension: original.pathExtension,
            in: current.deletingLastPathComponent(),
            ignoring: current,
            fileManager: fileManager
        )
        if destination.path != current.path {
            try fileManager.moveItem(at: current, to: destination)
        }
        return destination
    }
}

/// "Name.png", then "Name 2.png", "Name 3.png"… whichever is free first.
public enum UniqueFileName {
    public static func url(base: String, pathExtension: String, in directory: URL, ignoring source: URL? = nil, fileManager: FileManager = .default) -> URL {
        func candidate(_ index: Int) -> URL {
            let stem = index == 1 ? base : "\(base) \(index)"
            let file = directory.appendingPathComponent(stem)
            return pathExtension.isEmpty ? file : file.appendingPathExtension(pathExtension)
        }
        // On a case-insensitive disk the source itself "exists" under its new spelling; that's not a clash.
        let sourcePath = source?.standardizedFileURL.path.lowercased()
        var index = 1
        while true {
            let url = candidate(index)
            let isSource = url.standardizedFileURL.path.lowercased() == sourcePath
            if isSource || !fileManager.fileExists(atPath: url.path) { return url }
            index += 1
        }
    }
}
