import Foundation
import Testing
@testable import NameYourScreenshotCore

@Suite("DroppedFiles")
struct DroppedFilesTests {
    private func makeDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nys-drop-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @discardableResult
    private func touch(_ name: String, in dir: URL) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try Data("x".utf8).write(to: url)
        return url
    }

    @Test("keeps dropped images and skips other files")
    func filtersImages() throws {
        let dir = try makeDir()
        let png = try touch("b.png", in: dir)
        let jpg = try touch("a.JPG", in: dir)
        let pdf = try touch("doc.pdf", in: dir)

        let images = DroppedFiles.images(from: [png, pdf, jpg])

        #expect(images.map(\.lastPathComponent) == ["a.JPG", "b.png"])
    }

    @Test("opens a dropped folder one level deep, skipping hidden files and subfolders")
    func expandsFolders() throws {
        let dir = try makeDir()
        try touch("one.png", in: dir)
        try touch(".hidden.png", in: dir)
        let sub = dir.appendingPathComponent("Nested", isDirectory: true)
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try touch("deep.png", in: sub)

        #expect(DroppedFiles.images(from: [dir]).map(\.lastPathComponent) == ["one.png"])
    }

    @Test("counts a file once even if it's dropped with its folder")
    func deduplicates() throws {
        let dir = try makeDir()
        let file = try touch("one.png", in: dir)
        #expect(DroppedFiles.images(from: [dir, file]).count == 1)
    }

    @Test("includes images it already named, since dropping them means name them again")
    func includesAlreadyNamed() throws {
        let dir = try makeDir()
        let file = try touch("Named Before.png", in: dir)
        try OriginalNameTag.write("Screenshot 1.png", to: file)
        #expect(DroppedFiles.images(from: [file]) == [file])
    }
}
