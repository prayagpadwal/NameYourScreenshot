import CoreGraphics
import Foundation

/// How a screenshot was taken, as macOS records it on the file.
public enum CaptureKind: String, Sendable {
    case display, window, selection, unknown
}

/// One line of recognized text and where it sits, in Vision's normalized coordinates
/// (origin at the bottom left, 0…1 on both axes).
public struct RecognizedLine: Equatable, Sendable {
    public let text: String
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var top: Double { y + height }
    var centerX: Double { x + width / 2 }
    var centerY: Double { y + height / 2 }
}

/// The part of a screenshot to focus on (the front window), in Vision's normalized coordinates.
public struct FocusRect: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public static let whole = FocusRect(x: 0, y: 0, width: 1, height: 1)

    func contains(_ line: RecognizedLine) -> Bool {
        (x...(x + width)).contains(line.centerX) && (y...(y + height)).contains(line.centerY)
    }

    /// The line's position measured within this rect (0…1).
    func relative(_ line: RecognizedLine) -> (start: Double, end: Double, top: Double) {
        ((line.x - x) / width, (line.x + line.width - x) / width, (line.top - y) / height)
    }
}

/// The screenshot's text, sorted into what it's about and what's just around it.
public struct ArrangedText: Equatable, Sendable {
    /// The content, in reading order.
    public let main: [String]
    /// Tabs, address bars and sidebars around the content, in reading order. Usually not the subject.
    public let peripheral: [String]
    /// The biggest multi-word line in the content, a good title when there's no model.
    public let headline: String?
    /// The content nearest the middle of the screenshot (or front window), in reading order.
    public let center: [String]
}

/// Separates a screenshot's content from the Mac and app interface around it, so the name is about the
/// tweet or receipt in the screenshot rather than the browser it was in.
public enum TextLayout {
    /// The macOS menu bar's share of a full-screen capture's height (about 37 of 982 points, with margin).
    static let menuBarBand = 0.045
    /// Above this (within the window), a capture usually shows tabs, title and address bars.
    static let toolbarLine = 0.88
    /// A line that ends left of this is in a left sidebar or icon column.
    static let leftEdge = 0.2
    /// A line that starts right of this is in a right sidebar (trends, suggestions, scores…).
    static let rightEdge = 0.66
    /// Ignore a front window covering less than this share of the screenshot: it's likely a palette, not the focus.
    static let minimumFocusShare = 0.1
    /// How many lines to point out as being in the middle, and how far from it (share of the height) they may be.
    public static let centerLineCount = 5
    static let centerBand = 0.2
    /// Lines whose tops are this close (relative to their height) are on the same row.
    private static let sameRowTolerance = 0.6
    private static let minimumLetters = 3
    private static let minimumHeadlineLetters = 6

    /// Where `window` sits within `capture`, both in global screen points with the origin at the top left
    /// (as CGWindowList and macOS's capture-rect metadata report them). Nil when it's mostly not in the shot.
    public static func focus(window: CGRect, capture: CGRect) -> FocusRect? {
        let visible = window.intersection(capture)
        guard !visible.isNull, capture.width > 0, capture.height > 0,
              visible.width * visible.height >= capture.width * capture.height * minimumFocusShare
        else { return nil }
        let x = (visible.minX - capture.minX) / capture.width
        let topFromTop = (visible.minY - capture.minY) / capture.height
        let height = visible.height / capture.height
        return FocusRect(x: x, y: 1 - topFromTop - height, width: visible.width / capture.width, height: height)
    }

    public static func arrange(_ lines: [RecognizedLine], capture: CaptureKind, focus: FocusRect? = nil) -> ArrangedText {
        let kept = lines.filter { line in
            guard !isNoise(line.text) else { return false }
            return !(capture == .display && line.top > 1 - menuBarBand)
        }
        let hasChrome = capture == .display || capture == .window
        let frame = focus ?? .whole
        let isEdge: (RecognizedLine) -> Bool = { line in
            guard hasChrome else { return false }
            guard frame.contains(line) else { return true }
            let position = frame.relative(line)
            return position.top > toolbarLine || position.end < leftEdge || position.start > rightEdge
        }
        let main = kept.filter { !isEdge($0) }
        let peripheral = kept.filter(isEdge)

        return ArrangedText(
            main: readingOrder(main).map(\.text),
            peripheral: readingOrder(peripheral).map(\.text),
            headline: headline(in: main),
            center: centerLines(of: main, in: frame)
        )
    }

    private static func centerLines(of lines: [RecognizedLine], in frame: FocusRect) -> [String] {
        let middle = frame.y + frame.height / 2
        let maxDistance = frame.height * centerBand
        let nearest = lines
            .map { (line: $0, distance: abs($0.centerY - middle)) }
            .filter { $0.distance <= maxDistance }
            .sorted { $0.distance < $1.distance }
            .prefix(centerLineCount)
            .map(\.line)
        return readingOrder(nearest).map(\.text)
    }

    /// Stray symbols, single letters, bare numbers and icons misread as text.
    public static func isNoise(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let letters = trimmed.filter(\.isLetter).count
        let hasCJK = trimmed.unicodeScalars.contains { scalar in
            scalar.properties.isIdeographic || (0x3040...0x30FF).contains(scalar.value) || (0xAC00...0xD7AF).contains(scalar.value)
        }
        if hasCJK { return letters < 2 }
        if letters < minimumLetters { return true }

        // Mostly digits and symbols with only a few letters, like "ill 1.5K" (a chart icon and a count).
        let visible = trimmed.filter { !$0.isWhitespace }.count
        let nonLetterShare = Double(visible - letters) / Double(max(visible, 1))
        return letters < 5 && nonLetterShare > 0.4
    }

    private static func readingOrder(_ lines: [RecognizedLine]) -> [RecognizedLine] {
        let byTop = lines.sorted { $0.top > $1.top }
        var rows: [[RecognizedLine]] = []
        for line in byTop {
            if let first = rows.last?.first,
               abs(first.top - line.top) < max(first.height, line.height) * sameRowTolerance {
                rows[rows.count - 1].append(line)
            } else {
                rows.append([line])
            }
        }
        return rows.flatMap { $0.sorted { $0.x < $1.x } }
    }

    private static func headline(in lines: [RecognizedLine]) -> String? {
        lines
            .filter { line in
                line.text.split(separator: " ").count >= 2 && line.text.filter(\.isLetter).count >= minimumHeadlineLetters
            }
            .max { $0.height < $1.height }?
            .text
    }
}
