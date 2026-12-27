import Foundation

/// Turns whatever the model (or OCR) produced into a file name macOS will accept and a person would choose.
public enum NameSanitizer {
    public static let maxLength = 60

    private static let labelPrefixes = ["suggested name", "file name", "filename", "name", "title"]
    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "webp"]
    private static let smallWords: Set<String> = ["a", "an", "and", "as", "at", "by", "for", "from", "in", "of", "on", "or", "the", "to", "with"]
    /// Characters that are illegal or awkward in macOS file names, replaced with spaces.
    private static let forbidden = CharacterSet(charactersIn: "/\\:*?\"<>|`")
        .union(.controlCharacters)
        .union(.newlines)
    private static let wrappers = CharacterSet(charactersIn: "\"'“”‘’`*_#")
    private static let trailingJunk = CharacterSet(charactersIn: " .,;:-–—!").union(.whitespaces)

    /// Returns a clean name, or `nil` when nothing usable is left.
    public static func sanitize(_ raw: String) -> String? {
        let firstLine = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""

        var name = stripLabel(firstLine).trimmingCharacters(in: wrappers.union(.whitespaces))
        name = stripImageExtension(name)
        name = name.replacingOccurrences(of: "_", with: " ")
        name = String(String.UnicodeScalarView(name.unicodeScalars.map { forbidden.contains($0) ? " " : $0 }))
        name = collapseWhitespace(name)
        name = trimEdges(name)
        guard name.rangeOfCharacter(from: .alphanumerics) != nil else { return nil }

        name = fixCasing(name)
        name = truncate(name)
        return name.isEmpty ? nil : name
    }

    private static func stripLabel(_ text: String) -> String {
        let lower = text.lowercased()
        for label in labelPrefixes where lower.hasPrefix(label + ":") {
            return String(text.dropFirst(label.count + 1))
        }
        return text
    }

    private static func stripImageExtension(_ text: String) -> String {
        let ext = (text as NSString).pathExtension.lowercased()
        guard imageExtensions.contains(ext) else { return text }
        return (text as NSString).deletingPathExtension
    }

    private static func collapseWhitespace(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func trimEdges(_ text: String) -> String {
        let leadingTrimmed = text.drop { $0 == "." || $0 == " " || $0 == "-" }
        return String(leadingTrimmed).trimmingCharacters(in: trailingJunk)
    }

    /// Leaves mixed case ("FaceTime", "iPhone") alone; fixes names that are all upper or all lower case.
    private static func fixCasing(_ text: String) -> String {
        let letters = text.filter(\.isLetter)
        let isAllUpper = letters.count > 3 && letters == letters.uppercased()
        let isAllLower = letters == letters.lowercased()
        guard isAllUpper || isAllLower else { return text }

        let words = text.lowercased().split(separator: " ").map(String.init)
        return words.enumerated().map { index, word in
            if index > 0 && smallWords.contains(word) { return word }
            return word.prefix(1).uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }

    private static func truncate(_ text: String) -> String {
        guard text.count > maxLength else { return text }
        let cut = String(text.prefix(maxLength))
        let atWord = cut.range(of: " ", options: .backwards).map { String(cut[..<$0.lowerBound]) } ?? cut
        return atWord.trimmingCharacters(in: trailingJunk)
    }
}
