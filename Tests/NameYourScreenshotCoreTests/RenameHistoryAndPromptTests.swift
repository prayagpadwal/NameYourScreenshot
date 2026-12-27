import Foundation
import Testing
@testable import NameYourScreenshotCore

@Suite("RenameHistory")
struct RenameHistoryTests {
    private func record(_ n: Int) -> RenameRecord {
        RenameRecord(
            originalURL: URL(fileURLWithPath: "/tmp/Screenshot \(n).png"),
            renamedURL: URL(fileURLWithPath: "/tmp/Name \(n).png"),
            date: Date(timeIntervalSince1970: TimeInterval(n))
        )
    }

    @Test("adds newest first without changing the original value")
    func addsNewestFirst() {
        let empty = RenameHistory(limit: 3)
        let one = empty.adding(record(1))
        let two = one.adding(record(2))

        #expect(empty.records.isEmpty)
        #expect(one.records.count == 1)
        #expect(two.records.map(\.renamedURL.lastPathComponent) == ["Name 2.png", "Name 1.png"])
    }

    @Test("keeps only the latest entries up to its limit")
    func respectsLimit() {
        let history = (1...5).reduce(RenameHistory(limit: 3)) { $0.adding(record($1)) }
        #expect(history.records.count == 3)
        #expect(history.records.first?.renamedURL.lastPathComponent == "Name 5.png")
    }

    @Test("removes an entry by id")
    func removesById() {
        let first = record(1)
        let history = RenameHistory(limit: 5).adding(first).adding(record(2))
        #expect(history.removing(id: first.id).records.count == 1)
    }

    @Test("round-trips through JSON")
    func codable() throws {
        let history = RenameHistory(limit: 5).adding(record(1))
        let data = try JSONEncoder().encode(history)
        #expect(try JSONDecoder().decode(RenameHistory.self, from: data) == history)
    }
}

@Suite("NamingPrompt")
struct NamingPromptTests {
    @Test("puts the most prominent text, labels and app into the prompt")
    func includesContext() {
        let context = ScreenshotContext(
            textLines: ["Juniper Bakery", "Oat latte $5.25", "Total $9.25"],
            imageLabels: ["receipt", "document"],
            appName: "Safari"
        )
        let prompt = NamingPrompt.make(for: context)
        #expect(prompt.contains("Juniper Bakery"))
        #expect(prompt.contains("receipt"))
        #expect(prompt.contains("Safari"))
    }

    @Test("caps how much text it sends to the model")
    func capsText() {
        let lines = (1...500).map { "Line number \($0) with some words" }
        let prompt = NamingPrompt.make(for: ScreenshotContext(textLines: lines, imageLabels: [], appName: nil))
        #expect(prompt.count < NamingPrompt.maxTextCharacters + 500)
    }

    @Test("falls back to the most prominent text line when there is no model")
    func textFallback() {
        let context = ScreenshotContext(textLines: ["", "  Weekly Standup Notes  ", "agenda"], imageLabels: ["document"], appName: nil)
        #expect(NamingPrompt.fallbackName(for: context) == "Weekly Standup Notes")
    }

    @Test("sends main content first and marks the edges as probably not the subject")
    func separatesMainFromEdges() {
        let context = ScreenshotContext(
            textLines: ["five apps i use every day", "example.com/desk-setup"],
            imageLabels: [],
            appName: "Google Chrome",
            peripheralLines: ["Who to follow", "For you"]
        )
        let prompt = NamingPrompt.make(for: context)
        let main = prompt.range(of: "five apps i use")
        let edges = prompt.range(of: "Who to follow")
        #expect(main != nil && edges != nil)
        #expect(main!.lowerBound < edges!.lowerBound)
        #expect(prompt.contains("not the subject"))
    }

    @Test("points the model at the text in the middle of the screen")
    func includesCenterText() {
        let context = ScreenshotContext(
            textLines: ["Claude: $20/month", "five apps i use every day"],
            imageLabels: [],
            appName: nil,
            centerLines: ["five apps i use every day"]
        )
        let prompt = NamingPrompt.make(for: context)
        #expect(prompt.contains("middle of the screen"))
        #expect(prompt.components(separatedBy: "five apps i use").count == 3)
    }

    @Test("prefers the headline over the first line for the no-model name")
    func fallbackUsesHeadline() {
        let context = ScreenshotContext(
            textLines: ["Back to results", "Lisbon Trip Checklist"],
            imageLabels: [],
            appName: nil,
            headline: "Lisbon Trip Checklist"
        )
        #expect(NamingPrompt.fallbackName(for: context) == "Lisbon Trip Checklist")
    }

    @Test("uses image labels when the screenshot has no text")
    func labelFallback() {
        let context = ScreenshotContext(textLines: [], imageLabels: ["mountain", "snow"], appName: "Photos")
        #expect(NamingPrompt.fallbackName(for: context) == "Mountain Snow in Photos")
    }
}
