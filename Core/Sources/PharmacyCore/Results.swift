import Foundation

public struct PharmacyResult: Identifiable, Equatable, Sendable {
    public let pharmacy: Pharmacy
    public let metres: Double
    public let hours: HoursInfo
    public var id: String { pharmacy.id }
}

public enum Nearest: Equatable, Sendable {
    /// No pharmacy within reach: the data covers Finland only.
    case outsideCoverage
    /// Nearest first. Empty when the filter leaves nothing.
    case found([PharmacyResult])

    public static let resultCount = 10
    public static let coverageLimit = 100_000.0

    public static func find(
        from origin: Coordinates, in pharmacies: [Pharmacy], at now: Date, openOnly: Bool,
        hours: (String?, Date) -> HoursInfo = HoursInfo.init(value:at:)
    ) -> Nearest {
        let reachable = pharmacies
            .map { (pharmacy: $0, metres: origin.distance(to: $0.coordinates)) }
            .filter { $0.metres <= coverageLimit }
            .sorted { $0.metres < $1.metres }
        if reachable.isEmpty { return .outsideCoverage }

        var results: [PharmacyResult] = []
        for (pharmacy, metres) in reachable {
            if results.count == resultCount { break }
            let info = hours(pharmacy.hours, now)
            if !openOnly || info.status == .open {
                results.append(PharmacyResult(pharmacy: pharmacy, metres: metres, hours: info))
            }
        }
        return .found(results)
    }
}
