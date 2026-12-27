import Foundation
import ImageIO
import Vision

/// Reads a screenshot on the Mac with Apple's Vision framework: its text, and what the image looks like.
public enum ScreenshotReader {
    public enum ReadError: Error, LocalizedError {
        case unreadableImage(String)

        public var errorDescription: String? {
            switch self {
            case let .unreadableImage(path): "Couldn't open the image at \(path)."
            }
        }
    }

    private static let maxLines = 40
    private static let maxLabels = 5
    private static let minimumLabelConfidence: Float = 0.3

    /// Synchronous and CPU-heavy: call it off the main thread.
    /// `frontWindow` is the front app's window in global screen points (top-left origin), when known.
    public static func context(for url: URL, appName: String?, frontWindow: CGRect? = nil) throws -> ScreenshotContext {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw ReadError.unreadableImage(url.path) }

        let textRequest = VNRecognizeTextRequest()
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = true
        textRequest.automaticallyDetectsLanguage = true

        let labelRequest = VNClassifyImageRequest()

        try VNImageRequestHandler(cgImage: image, options: [:]).perform([textRequest, labelRequest])

        let capture = ScreenshotDetector.captureKind(of: url)
        // Only a full-screen shot shows other windows around the one you were using.
        let focus: FocusRect? = if capture == .display, let frontWindow, let rect = ScreenshotDetector.captureRect(of: url) {
            TextLayout.focus(window: frontWindow, capture: rect)
        } else {
            nil
        }
        let arranged = TextLayout.arrange(recognizedLines(textRequest.results ?? []), capture: capture, focus: focus)
        return ScreenshotContext(
            textLines: Array(arranged.main.prefix(maxLines)),
            imageLabels: topLabels(labelRequest.results ?? []),
            appName: appName,
            peripheralLines: Array(arranged.peripheral.prefix(maxLines)),
            headline: arranged.headline,
            centerLines: arranged.center
        )
    }

    private static func recognizedLines(_ observations: [VNRecognizedTextObservation]) -> [RecognizedLine] {
        observations.compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox
            return RecognizedLine(text: text, x: box.minX, y: box.minY, width: box.width, height: box.height)
        }
    }

    private static func topLabels(_ observations: [VNClassificationObservation]) -> [String] {
        observations
            .filter { $0.confidence >= minimumLabelConfidence }
            .sorted { $0.confidence > $1.confidence }
            .prefix(maxLabels)
            .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }
    }
}
