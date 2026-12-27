import Foundation

/// What we know about a screenshot before naming it. Nothing here leaves the Mac.
public struct ScreenshotContext: Equatable, Sendable {
    /// The content's text, in reading order.
    public let textLines: [String]
    /// On-device image classification labels, most confident first (e.g. "receipt", "mountain").
    public let imageLabels: [String]
    /// The app that was in front when the screenshot was taken, if known.
    public let appName: String?
    /// Text around the content: tabs, address bars, sidebars.
    public let peripheralLines: [String]
    /// The biggest multi-word line in the content, if any.
    public let headline: String?
    /// The content nearest the middle of the screen, where the subject usually is.
    public let centerLines: [String]

    public init(
        textLines: [String],
        imageLabels: [String],
        appName: String?,
        peripheralLines: [String] = [],
        headline: String? = nil,
        centerLines: [String] = []
    ) {
        self.textLines = textLines
        self.imageLabels = imageLabels
        self.appName = appName
        self.peripheralLines = peripheralLines
        self.headline = headline
        self.centerLines = centerLines
    }
}

/// The instructions and prompt for the on-device model, plus a no-model fallback.
public enum NamingPrompt {
    public static let maxTextCharacters = 1_200
    private static let maxFallbackWords = 6

    public static let instructions = """
        You name screenshot files on a Mac. You get the text read from one screenshot: its main content, \
        and separately the text around it (menus, tabs, address bars, sidebars). \
        Reply with a short, specific, human name for the file, 2 to 6 words in Title Case, saying what \
        the main content is about: the post, article, message, receipt, chart or page someone wanted to keep. \
        Mention who it's from or which site when that's clear (for example "Maya Post on Notion Templates", \
        "Juniper Bakery Receipt", "Lisbon Trip Checklist", "Zoom Call with Design Team"). \
        The app or browser (Chrome, Safari, Finder…), its menus, tabs, profiles and sidebars are not the subject: \
        never name the screenshot after them. When the content shows several posts or items, name the one in the \
        middle of the screen and say whose it is. Don't invent words that aren't in the text. \
        Never include dates, times, file extensions, quotes, emoji or the word "Screenshot". Summarize; don't copy long sentences.
        """

    public static func make(for context: ScreenshotContext) -> String {
        var sections: [String] = []
        if let app = context.appName, !app.isEmpty {
            sections.append("Taken while using: \(app) (the app itself is not the subject)")
        }
        if !context.imageLabels.isEmpty {
            sections.append("Image looks like: \(context.imageLabels.joined(separator: ", "))")
        }
        let main = cappedText(context.textLines, limit: maxTextCharacters)
        sections.append(main.isEmpty ? "Main content text: (none)" : "Main content text, in reading order:\n\(main)")
        // Only worth pointing out when there's more content than the middle alone.
        if !context.centerLines.isEmpty, context.centerLines.count < context.textLines.count {
            sections.append("Text in the middle of the screen (most likely the subject):\n\(context.centerLines.joined(separator: "\n"))")
        }
        let edges = cappedText(context.peripheralLines, limit: maxTextCharacters / 4)
        if !edges.isEmpty {
            sections.append("Text around the edges (tabs, address bar, sidebars; usually not the subject):\n\(edges)")
        }
        sections.append("Name for this screenshot:")
        return sections.joined(separator: "\n\n")
    }

    /// A reasonable name without the model: the headline, the first line of content, or the image labels.
    public static func fallbackName(for context: ScreenshotContext) -> String? {
        let firstLine = context.headline ?? context.textLines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.rangeOfCharacter(from: .letters) != nil }
        if let firstLine {
            let words = firstLine.split(separator: " ").prefix(maxFallbackWords).joined(separator: " ")
            if let name = NameSanitizer.sanitize(words) { return name }
        }
        guard !context.imageLabels.isEmpty else { return nil }
        let labels = context.imageLabels.prefix(2).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
        let withApp = context.appName.map { "\(labels) in \($0)" } ?? labels
        return NameSanitizer.sanitize(withApp)
    }

    private static func cappedText(_ lines: [String], limit: Int) -> String {
        var result: [String] = []
        var used = 0
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            guard used + trimmed.count <= limit else { break }
            result.append(trimmed)
            used += trimmed.count + 1
        }
        return result.joined(separator: "\n")
    }
}
