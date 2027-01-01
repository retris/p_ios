import Foundation
import Testing

/// Calculates contrast from the app's colour files. Xcode's audit gave different answers from run to run,
/// and flagged text that measures 9:1.
@Suite struct ColourTests {
    private typealias RGB = [Double]

    private static let assets = URL(filePath: #filePath)
        .deletingLastPathComponent().appending(path: "../../../App/Assets.xcassets").standardized

    /// The light and dark variants of a colour set.
    private static func colours(_ name: String) throws -> [RGB] {
        struct File: Decodable {
            struct Entry: Decodable { let color: Colour }
            struct Colour: Decodable { let components: [String: String] }
            let colors: [Entry]
        }
        let data = try Data(contentsOf: assets.appending(path: "\(name).colorset/Contents.json"))
        return try JSONDecoder().decode(File.self, from: data).colors.map { entry in
            ["red", "green", "blue"].map { Double(Int(entry.color.components[$0]!.dropFirst(2), radix: 16)!) / 255 }
        }
    }

    private static func luminance(_ colour: RGB) -> Double {
        let linear: RGB = colour.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    private static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let (first, second) = (luminance(a), luminance(b))
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    @Test(arguments: ["AccentColor", "SubtleText", "StatusOpen", "StatusClosed"])
    func textIsReadableOnEveryRow(name: String) throws {
        let accent = try Self.colours("AccentColor")
        // iOS grouped list: page and row, in light and dark.
        let surfaces: [(page: RGB, row: RGB)] = [([0.949, 0.949, 0.969], [1, 1, 1]), ([0, 0, 0], [0.11, 0.11, 0.118])]
        for (mode, text) in try Self.colours(name).enumerated() {
            let nearest = zip(accent[mode], surfaces[mode].row).map { $0 * 0.14 + $1 * 0.86 }
            for background in [surfaces[mode].page, surfaces[mode].row, nearest] {
                #expect(Self.contrast(text, background) >= 4.5)
            }
        }
    }

    @Test func buttonsAndPinsAreReadable() throws {
        for (text, background) in zip(try Self.colours("OnAccent"), try Self.colours("AccentColor")) {
            #expect(Self.contrast(text, background) >= 4.5)
        }
        for background in try Self.colours("Pin") + Self.colours("PinSelected") {
            #expect(Self.contrast([1, 1, 1], background) >= 4.5)
        }
    }
}
