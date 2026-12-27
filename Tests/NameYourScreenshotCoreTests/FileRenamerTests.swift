import Foundation
import Testing
@testable import NameYourScreenshotCore

@Suite("FileRenamer and OriginalNameTag")
struct FileRenamerTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nys-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeFile(_ name: String, in dir: URL) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try Data("png".utf8).write(to: url)
        return url
    }

    @Test("renames in place, keeps the extension and tags the original name")
    func renamesAndTags() throws {
        let dir = try makeTempDir()
        let file = try makeFile("Screenshot 2026-11-10 at 9.41.07 AM.png", in: dir)

        let record = try FileRenamer.rename(file, to: "Juniper Bakery Receipt")

        #expect(record.renamedURL.lastPathComponent == "Juniper Bakery Receipt.png")
        #expect(FileManager.default.fileExists(atPath: record.renamedURL.path))
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(OriginalNameTag.read(record.renamedURL) == "Screenshot 2026-11-10 at 9.41.07 AM.png")
    }

    @Test("adds a number when the name is taken")
    func avoidsCollisions() throws {
        let dir = try makeTempDir()
        _ = try makeFile("Bike Repair Quote.png", in: dir)
        let file = try makeFile("Screenshot A.png", in: dir)

        let record = try FileRenamer.rename(file, to: "Bike Repair Quote")

        #expect(record.renamedURL.lastPathComponent == "Bike Repair Quote 2.png")
    }

    @Test("keeps the creation and modification dates")
    func preservesDates() throws {
        let dir = try makeTempDir()
        let file = try makeFile("Screenshot B.png", in: dir)
        let past = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.creationDate: past, .modificationDate: past], ofItemAtPath: file.path)

        let record = try FileRenamer.rename(file, to: "Lisbon Trip Checklist")
        let attributes = try FileManager.default.attributesOfItem(atPath: record.renamedURL.path)

        #expect(attributes[.creationDate] as? Date == past)
        #expect(attributes[.modificationDate] as? Date == past)
    }

    @Test("undo puts the original name back and keeps the tag")
    func undoRestoresOriginalName() throws {
        let dir = try makeTempDir()
        let file = try makeFile("Screenshot C.png", in: dir)
        let record = try FileRenamer.rename(file, to: "Lisbon Trip Checklist")

        let restored = try FileRenamer.undo(record)

        #expect(restored.lastPathComponent == "Screenshot C.png")
        #expect(FileManager.default.fileExists(atPath: restored.path))
        #expect(OriginalNameTag.read(restored) == "Screenshot C.png")
    }

    @Test("undo fails clearly when the renamed file is gone")
    func undoMissingFileThrows() throws {
        let dir = try makeTempDir()
        let file = try makeFile("Screenshot D.png", in: dir)
        let record = try FileRenamer.rename(file, to: "Gone Soon")
        try FileManager.default.removeItem(at: record.renamedURL)

        #expect(throws: FileRenamer.RenameError.self) { try FileRenamer.undo(record) }
    }

    @Test("rejects a name that sanitizes to nothing")
    func rejectsEmptyName() throws {
        let dir = try makeTempDir()
        let file = try makeFile("Screenshot E.png", in: dir)

        #expect(throws: FileRenamer.RenameError.self) { try FileRenamer.rename(file, to: " / ") }
    }
}
