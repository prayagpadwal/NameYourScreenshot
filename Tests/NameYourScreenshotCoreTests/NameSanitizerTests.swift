import Testing
@testable import NameYourScreenshotCore

@Suite("NameSanitizer")
struct NameSanitizerTests {
    @Test("keeps a clean Title Case name as it is")
    func keepsCleanName() {
        #expect(NameSanitizer.sanitize("Juniper Bakery Receipt") == "Juniper Bakery Receipt")
    }

    @Test("turns snake case and shouting into Title Case words")
    func fixesSnakeCaseAndCaps() {
        #expect(NameSanitizer.sanitize("JUNIPER_BAKERY_RECEIPT") == "Juniper Bakery Receipt")
        #expect(NameSanitizer.sanitize("bike repair quote") == "Bike Repair Quote")
    }

    @Test("strips quotes, labels, extensions and extra lines")
    func stripsNoise() {
        #expect(NameSanitizer.sanitize("\"Lisbon Trip Checklist\"") == "Lisbon Trip Checklist")
        #expect(NameSanitizer.sanitize("Name: Lisbon Trip Checklist.png") == "Lisbon Trip Checklist")
        #expect(NameSanitizer.sanitize("Lisbon Trip Checklist\nThis screenshot shows a list.") == "Lisbon Trip Checklist")
    }

    @Test("removes characters macOS file names can't hold")
    func removesIllegalCharacters() {
        #expect(NameSanitizer.sanitize("Q3/Q4 Revenue: Draft") == "Q3 Q4 Revenue Draft")
        #expect(NameSanitizer.sanitize("..Hidden Looking Name") == "Hidden Looking Name")
    }

    @Test("keeps hyphens and mixed-case brand words")
    func keepsHyphensAndBrands() {
        #expect(NameSanitizer.sanitize("Follow-Up Notes for Client") == "Follow-Up Notes for Client")
        #expect(NameSanitizer.sanitize("YouTube Sourdough Tutorial") == "YouTube Sourdough Tutorial")
    }

    @Test("cuts long names at a word boundary")
    func truncatesAtWordBoundary() {
        let long = String(repeating: "Wonderful ", count: 20)
        let result = NameSanitizer.sanitize(long)
        #expect(result != nil)
        #expect((result ?? "").count <= NameSanitizer.maxLength)
        #expect(!(result ?? "").hasSuffix(" "))
        #expect((result ?? "").hasSuffix("Wonderful"))
    }

    @Test("returns nil when nothing usable is left")
    func returnsNilForEmpty() {
        #expect(NameSanitizer.sanitize("   ") == nil)
        #expect(NameSanitizer.sanitize("\"\"") == nil)
        #expect(NameSanitizer.sanitize("/:/") == nil)
    }
}
