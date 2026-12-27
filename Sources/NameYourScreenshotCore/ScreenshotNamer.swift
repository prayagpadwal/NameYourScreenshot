import Foundation
import FoundationModels

@Generable
struct GeneratedName {
    @Guide(description: "A 2 to 6 word Title Case file name describing what the screenshot is about, with no date, extension or quotes")
    let name: String
}

/// Picks a name with Apple's on-device model, falling back to the screenshot's own text when the model
/// isn't available (Apple Intelligence off, still downloading, or a refusal).
public struct ScreenshotNamer: Sendable {
    public static let lastResortName = "Screenshot"

    public enum Source: String, Sendable {
        case model = "Apple Intelligence"
        case text = "Text in the screenshot"
        case none = "Nothing to go on"
    }

    public init() {}

    public var modelStatus: String {
        switch SystemLanguageModel.default.availability {
        case .available: "Apple Intelligence is on"
        case .unavailable(.appleIntelligenceNotEnabled): "Apple Intelligence is off: names come from the text in each screenshot"
        case .unavailable(.modelNotReady): "Apple Intelligence is getting ready: names come from text for now"
        case .unavailable(.deviceNotEligible): "This Mac can't run Apple Intelligence: names come from text"
        case .unavailable: "Apple Intelligence isn't available: names come from text"
        }
    }

    public func name(for context: ScreenshotContext) async -> (name: String, source: Source) {
        if case .available = SystemLanguageModel.default.availability,
           let name = await modelName(for: context) {
            return (name, .model)
        }
        if let name = NamingPrompt.fallbackName(for: context) {
            return (name, .text)
        }
        return (Self.lastResortName, .none)
    }

    private func modelName(for context: ScreenshotContext) async -> String? {
        // A fresh session per screenshot: no transcript building up, and one file's text never reaches another's prompt.
        let session = LanguageModelSession(instructions: NamingPrompt.instructions)
        do {
            let response = try await session.respond(
                to: NamingPrompt.make(for: context),
                generating: GeneratedName.self,
                options: GenerationOptions(temperature: 0.2)
            )
            return NameSanitizer.sanitize(response.content.name)
        } catch {
            NSLog("NameYourScreenshot: the on-device model couldn't name this one (%@); using its text instead.", String(describing: error))
            return nil
        }
    }
}
