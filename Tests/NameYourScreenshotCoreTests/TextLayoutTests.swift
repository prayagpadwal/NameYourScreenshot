import CoreGraphics
import Testing
@testable import NameYourScreenshotCore

/// Positions use Vision's normalized coordinates: origin at the bottom left, 0…1 on both axes.
@Suite("TextLayout")
struct TextLayoutTests {
    private func line(_ text: String, x: Double = 0.4, top: Double, width: Double = 0.2, height: Double = 0.02) -> RecognizedLine {
        RecognizedLine(text: text, x: x, y: top - height, width: width, height: height)
    }

    @Test("drops the macOS menu bar from full-screen screenshots")
    func dropsMenuBar() {
        let lines = [
            line("Chrome File Edit View History", x: 0.02, top: 0.995),
            line("Tue Nov 10 7:19 PM", x: 0.85, top: 0.995, width: 0.12),
            line("five apps i use every day", top: 0.6),
        ]
        let arranged = TextLayout.arrange(lines, capture: .display)
        #expect(arranged.main == ["five apps i use every day"])
        #expect(!arranged.peripheral.contains { $0.contains("Chrome File") })
    }

    @Test("keeps the top line of a selection, which has no menu bar")
    func keepsTopOfSelection() {
        let arranged = TextLayout.arrange([line("Weekly Standup Notes", top: 0.99)], capture: .selection)
        #expect(arranged.main == ["Weekly Standup Notes"])
    }

    @Test("puts sidebars and tab strips at the edges of full-screen and window captures")
    func separatesEdges() {
        let lines = [
            line("Who to follow", x: 0.82, top: 0.7, width: 0.12),
            line("Home Explore Notifications", x: 0.03, top: 0.7, width: 0.12),
            line("Movies Sam's post X", top: 0.94),
            line("five apps i use every day", top: 0.6),
        ]
        let display = TextLayout.arrange(lines, capture: .display)
        #expect(display.main == ["five apps i use every day"])
        #expect(Set(display.peripheral) == ["Movies Sam's post X", "Home Explore Notifications", "Who to follow"])

        let selection = TextLayout.arrange(lines, capture: .selection)
        #expect(selection.peripheral.isEmpty)
        #expect(selection.main.count == 4)
    }

    @Test("drops OCR noise: stray symbols, single letters and bare numbers")
    func dropsNoise() {
        let lines = ["X", "贝", "米", "178", "• 78", "+", "ill 1.5K", "Build in Public"].enumerated().map { index, text in
            line(text, top: 0.8 - Double(index) * 0.05)
        }
        #expect(TextLayout.arrange(lines, capture: .selection).main == ["Build in Public"])
    }

    @Test("keeps short CJK words that carry meaning")
    func keepsCJKWords() {
        #expect(!TextLayout.isNoise("截屏"))
        #expect(TextLayout.isNoise("贝"))
    }

    @Test("orders text top to bottom, then left to right within a row")
    func readingOrder() {
        let lines = [
            line("third row", top: 0.4),
            line("right", x: 0.6, top: 0.7, width: 0.1),
            line("left", x: 0.3, top: 0.705, width: 0.1),
            line("second row", top: 0.55),
        ]
        #expect(TextLayout.arrange(lines, capture: .selection).main == ["left", "right", "second row", "third row"])
    }

    @Test("turns the front window's screen position into a focus area within the screenshot")
    func focusFromWindow() throws {
        // A 1470×956 screen; Chrome's window starts 378pt from the left, just under the 33pt menu bar.
        let capture = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let window = CGRect(x: 378, y: 33, width: 1092, height: 860)

        let focus = try #require(TextLayout.focus(window: window, capture: capture))

        #expect(abs(focus.x - 378.0 / 1470) < 0.001)
        #expect(abs(focus.width - 1092.0 / 1470) < 0.001)
        #expect(abs(focus.y - (1 - (33.0 + 860) / 956)) < 0.001)
        #expect(abs(focus.height - 860.0 / 956) < 0.001)
    }

    @Test("has no focus when the window isn't in the screenshot")
    func noFocusOutsideCapture() {
        let capture = CGRect(x: 0, y: 0, width: 1470, height: 956)
        #expect(TextLayout.focus(window: CGRect(x: 2000, y: 0, width: 800, height: 600), capture: capture) == nil)
    }

    @Test("with a front window, text in other windows and the window's own sidebars is background")
    func focusOnFrontWindow() {
        let focus = FocusRect(x: 0.25, y: 0.05, width: 0.75, height: 0.9)
        let lines = [
            line("Downloads Archive Print Preview", x: 0.02, top: 0.8, width: 0.15),   // Finder, another window
            line("five apps i use every day", x: 0.36, top: 0.6, width: 0.2),          // the post
            line("example.com/desk-setup", x: 0.36, top: 0.56, width: 0.15),
            line("NFL Commanders Giants", x: 0.76, top: 0.6, width: 0.12),             // the window's right sidebar
            line("x.com/home", x: 0.34, top: 0.92, width: 0.1),                         // address bar
        ]
        let arranged = TextLayout.arrange(lines, capture: .display, focus: focus)
        #expect(arranged.main == ["five apps i use every day", "example.com/desk-setup"])
        #expect(Set(arranged.peripheral) == ["Downloads Archive Print Preview", "NFL Commanders Giants", "x.com/home"])
    }

    @Test("finds the content nearest the middle, where the subject usually is")
    func centerLines() {
        let lines = [
            line("Claude: $20/month", top: 0.92),
            line("Smart AI user", top: 0.8),
            line("five apps i use every day", top: 0.55),
            line("example.com/desk-setup", top: 0.5),
            line("Build in Public", top: 0.12),
        ]
        let arranged = TextLayout.arrange(lines, capture: .selection)
        #expect(Array(arranged.center.prefix(2)) == ["five apps i use every day", "example.com/desk-setup"])
        #expect(!arranged.center.contains("Claude: $20/month"))
        #expect(arranged.center.count <= TextLayout.centerLineCount)
    }

    @Test("picks the biggest multi-word line in the main content as the headline")
    func headline() {
        let lines = [
            line("Lisbon Trip Checklist", top: 0.8, height: 0.06),
            line("Rain jacket", top: 0.6),
            line("BIG", top: 0.5, height: 0.1),
        ]
        #expect(TextLayout.arrange(lines, capture: .selection).headline == "Lisbon Trip Checklist")
    }
}
