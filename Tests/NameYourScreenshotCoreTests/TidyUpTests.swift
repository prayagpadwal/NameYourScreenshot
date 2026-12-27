import Foundation
import Testing
@testable import NameYourScreenshotCore

@Suite("Tidy Up")
struct TidyUpTests {
    private func makeDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nys-tidy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func makeFile(_ name: String, in dir: URL, screenshot: Bool, created: Date) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try Data("png".utf8).write(to: url)
        try FileManager.default.setAttributes([.creationDate: created], ofItemAtPath: url.path)
        if screenshot {
            let data = try PropertyListSerialization.data(fromPropertyList: true, format: .binary, options: 0)
            _ = data.withUnsafeBytes { setxattr(url.path, ScreenshotDetector.screenCaptureAttribute, $0.baseAddress, data.count, 0, 0) }
        }
        return url
    }

    @Test("finds screenshots that haven't been named yet, oldest first")
    func findsUntouchedScreenshots() throws {
        let dir = try makeDir()
        _ = try makeFile("Screenshot B.png", in: dir, screenshot: true, created: Date(timeIntervalSince1970: 2_000))
        _ = try makeFile("Screenshot A.png", in: dir, screenshot: true, created: Date(timeIntervalSince1970: 1_000))
        _ = try makeFile("Holiday.png", in: dir, screenshot: false, created: Date(timeIntervalSince1970: 500))
        let handled = try makeFile("Already Named.png", in: dir, screenshot: true, created: Date(timeIntervalSince1970: 100))
        try OriginalNameTag.write("Screenshot Z.png", to: handled)

        let found = try ScreenshotDetector.untouchedScreenshots(in: dir)

        #expect(found.map(\.lastPathComponent) == ["Screenshot A.png", "Screenshot B.png"])
    }

    @Test("reads how the screenshot was taken")
    func readsCaptureKind() throws {
        let dir = try makeDir()
        let url = try makeFile("Screenshot C.png", in: dir, screenshot: true, created: Date())
        let data = try PropertyListSerialization.data(fromPropertyList: "display", format: .binary, options: 0)
        _ = data.withUnsafeBytes { setxattr(url.path, ScreenshotDetector.captureTypeAttribute, $0.baseAddress, data.count, 0, 0) }

        #expect(ScreenshotDetector.captureKind(of: url) == .display)
        #expect(ScreenshotDetector.captureKind(of: dir.appendingPathComponent("missing.png")) == .unknown)
    }

    @Test("history can pick out and drop one batch")
    func batches() {
        let batch = UUID()
        let inBatch = RenameRecord(originalURL: URL(fileURLWithPath: "/a"), renamedURL: URL(fileURLWithPath: "/b"), batchID: batch)
        let single = RenameRecord(originalURL: URL(fileURLWithPath: "/c"), renamedURL: URL(fileURLWithPath: "/d"))
        let history = RenameHistory().adding(inBatch).adding(single)

        #expect(history.records(inBatch: batch) == [inBatch])
        #expect(history.removing(batch: batch).records == [single])
    }
}
