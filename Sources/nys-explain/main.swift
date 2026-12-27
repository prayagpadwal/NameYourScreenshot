// Developer tool: shows what NameYourScreenshot reads from an image and the name it would pick, without renaming.
// Usage: swift run nys-explain <image> [<image>…] [--app "Google Chrome"] [--window x,y,width,height]
// --window is the front window in screen points (top-left origin), as it was when the screenshot was taken.
import CoreGraphics
import Foundation
import NameYourScreenshotCore

/// Splits `--name value` options from the image paths.
func parse(_ raw: [String]) -> (options: [String: String], paths: [String]) {
    var options: [String: String] = [:]
    var paths: [String] = []
    var index = 0
    while index < raw.count {
        if raw[index].hasPrefix("--"), index + 1 < raw.count {
            options[raw[index]] = raw[index + 1]
            index += 2
        } else {
            paths.append(raw[index])
            index += 1
        }
    }
    return (options, paths)
}

let (options, arguments) = parse(Array(CommandLine.arguments.dropFirst()))
let appName = options["--app"]
let frontWindow: CGRect? = options["--window"].flatMap { value in
    let numbers = value.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
    return numbers.count == 4 ? CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]) : nil
}
guard !arguments.isEmpty else {
    FileHandle.standardError.write(Data("Usage: nys-explain <image> [<image>…] [--app NAME]\n".utf8))
    exit(64)
}

let namer = ScreenshotNamer()
print(namer.modelStatus)
for path in arguments {
    let url = URL(fileURLWithPath: path)
    print("\n=== \(url.lastPathComponent)")
    do {
        let context = try ScreenshotReader.context(for: url, appName: appName, frontWindow: frontWindow)
        print("--- prompt sent to the model:\n\(NamingPrompt.make(for: context))")
        let (name, source) = await namer.name(for: context)
        print("--- name: \(name)   (from: \(source.rawValue))")
    } catch {
        print("error: \(error.localizedDescription)")
    }
}
