import Foundation
import Testing
@testable import PharmacyCore

private let helsinki = Coordinates(lat: 60.1699, lon: 24.9384)
private let tampere = Coordinates(lat: 61.4978, lon: 23.761)
private let rovaniemi = Coordinates(lat: 66.5039, lon: 25.7294)

@Test func distancesMatchKnownCityDistancesWithinOnePercent() {
    #expect(abs(helsinki.distance(to: tampere) / 1000 - 161) < 1.6)
    #expect(abs(helsinki.distance(to: rovaniemi) / 1000 - 705) < 7)
    #expect(helsinki.distance(to: helsinki) == 0)
}

@Test(arguments: [
    (347, "fi", "350 m"), (997, "en", "1.0 km"), (1234, "fi", "1,2 km"), (48_600, "en", "49 km"),
])
func formatsDistancesForEachLanguage(metres: Double, language: String, expected: String) {
    let text = formatDistance(metres, locale: Locale(identifier: language))
    #expect(text.replacing("\u{a0}", with: " ") == expected)
}
