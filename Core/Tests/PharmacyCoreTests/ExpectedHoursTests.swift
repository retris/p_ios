import Foundation
import Testing
@testable import PharmacyCore

/// Compares the parser with opening_hours.js for every distinct string in the data and every day of
/// more than a year, before the app's own holiday rule. scripts/update-data.sh writes the fixture.
@Suite struct ExpectedHoursTests {
    private struct Fixture: Decodable {
        struct Entry: Decodable {
            let value: String
            let kinds: [String]
            let days: String
        }

        let firstDay: String
        let dayCount: Int
        let expected: [Entry]
    }

    /// Strings the app calls unknown on purpose. New ones must be looked at before they are added here.
    private static let leftUnknown: Set = [
        // "On odd weeks" and "on even weeks", without saying which of the hours that limits.
        #"Mo-Fr 09:00-19:00; Sa 09:00-17:00; Su 11:00-16:00 || "parittomina viikkoina""#,
        #"Mo-Fr 08:00-18:00; Sa 09:00-15:00; Su 11:00-16:00 || "parillisina viikkoina""#,
    ]

    @Test func matchesTheJavaScriptLibrary() throws {
        let url = try #require(Bundle.module.url(forResource: "expected-hours", withExtension: "json", subdirectory: "Fixtures"))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        #expect(fixture.firstDay == "2026-12-28" && fixture.expected.count > 300)
        let dates = (0..<fixture.dayCount).map(CivilDate(2026, 12, 28).adding)

        var unknown: Set<String> = []
        for entry in fixture.expected {
            guard let hours = OpeningHours(entry.value) else {
                unknown.insert(entry.value)
                continue
            }
            let days = entry.days.map { entry.kinds[$0.wholeNumberValue!] }
            try #require(days.count == dates.count)
            let differences = zip(dates, days).compactMap { date, expected -> String? in
                let actual = hours.day(date).spans
                    .map { "\($0.state == .unknown ? "?" : "")\($0.from)-\($0.to)" }
                    .joined(separator: ",")
                return actual == expected ? nil : "\(date.year)-\(date.month)-\(date.day): \(actual), expected \(expected)"
            }
            #expect(differences.isEmpty, "\(entry.value): \(differences.prefix(3))")
        }
        #expect(unknown == Self.leftUnknown)
    }
}
