import Foundation

/// Recent renames, newest first. A value type: every change returns a new history.
public struct RenameHistory: Codable, Equatable, Sendable {
    public static let defaultLimit = 50

    public let limit: Int
    public let records: [RenameRecord]

    public init(limit: Int = defaultLimit, records: [RenameRecord] = []) {
        self.limit = max(1, limit)
        self.records = Array(records.prefix(max(1, limit)))
    }

    public func adding(_ record: RenameRecord) -> RenameHistory {
        RenameHistory(limit: limit, records: [record] + records)
    }

    public func removing(id: RenameRecord.ID) -> RenameHistory {
        RenameHistory(limit: limit, records: records.filter { $0.id != id })
    }

    public func records(inBatch batchID: UUID) -> [RenameRecord] {
        records.filter { $0.batchID == batchID }
    }

    public func removing(batch batchID: UUID) -> RenameHistory {
        RenameHistory(limit: limit, records: records.filter { $0.batchID != batchID })
    }

    /// The most recent Tidy Up still in the history, if any.
    public var latestBatchID: UUID? {
        records.first { $0.batchID != nil }?.batchID
    }
}

/// Saves the history as JSON in Application Support.
public struct RenameHistoryStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func defaultStore() -> RenameHistoryStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return RenameHistoryStore(fileURL: base.appendingPathComponent("NameYourScreenshot/history.json"))
    }

    /// An empty history when there's nothing saved yet; throws if the saved file is unreadable.
    public func load() throws -> RenameHistory {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return RenameHistory() }
        return try JSONDecoder().decode(RenameHistory.self, from: Data(contentsOf: fileURL))
    }

    public func save(_ history: RenameHistory) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(history).write(to: fileURL, options: .atomic)
    }
}
