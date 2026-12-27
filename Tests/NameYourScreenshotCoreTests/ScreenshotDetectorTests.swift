import Foundation
import Testing
@testable import NameYourScreenshotCore

@Suite("ScreenshotDetector")
struct ScreenshotDetectorTests {
    private func makeFile(_ name: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nys-detect-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try Data("png".utf8).write(to: url)
        return url
    }

    /// macOS marks screenshots with this attribute, a binary property list holding `true`.
    private func markAsScreenshot(_ url: URL) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: true, format: .binary, options: 0)
        let result = data.withUnsafeBytes { bytes in
            setxattr(url.path, ScreenshotDetector.screenCaptureAttribute, bytes.baseAddress, data.count, 0, 0)
        }
        #expect(result == 0)
    }

    @Test("recognizes a file macOS marked as a screenshot")
    func detectsMarkedScreenshot() throws {
        let url = try makeFile("Whatever.png")
        try markAsScreenshot(url)
        #expect(ScreenshotDetector.isScreenshot(url))
    }

    @Test("ignores an ordinary image")
    func ignoresOrdinaryImage() throws {
        let url = try makeFile("Holiday.png")
        #expect(!ScreenshotDetector.isScreenshot(url))
    }

    @Test("skips hidden files, non-images and files it already handled")
    func candidateFiltering() throws {
        let hidden = try makeFile(".Screenshot 2026-11-10 at 9.41.07 AM.png")
        let text = try makeFile("notes.txt")
        let handled = try makeFile("Screenshot F.png")
        try OriginalNameTag.write("Screenshot F.png", to: handled)
        let fresh = try makeFile("Screenshot G.png")

        #expect(!ScreenshotDetector.isRenameCandidate(hidden))
        #expect(!ScreenshotDetector.isRenameCandidate(text))
        #expect(!ScreenshotDetector.isRenameCandidate(handled))
        #expect(ScreenshotDetector.isRenameCandidate(fresh))
    }
}
