import Foundation
import Testing
@testable import PharmacyCore

private let origin = Coordinates(lat: 60, lon: 25)
private let now = Date(timeIntervalSince1970: 0)
// Roughly 1.1 km apart, heading north. Every third one is open, the rest alternate closed and unknown.
private let pharmacies = (0..<40).map {
    Pharmacy(id: "node/\($0)", lat: 60 + Double($0 + 1) / 100, lon: 25, hours: ["closed", "unknown", "open"][$0 % 3])
}

private func find(from origin: Coordinates = origin, in places: [Pharmacy] = pharmacies, openOnly: Bool) -> Nearest {
    Nearest.find(from: origin, in: places, at: now, openOnly: openOnly) { value, _ in
        HoursInfo(status: value == "open" ? .open : value == "closed" ? .closed : .unknown, today: nil, holidayUncertain: false)
    }
}

@Test func returnsTheTenNearestInOrder() {
    guard case .found(let results) = find(in: pharmacies.reversed(), openOnly: false) else { return #expect(Bool(false)) }
    #expect(results.map(\.id) == (0..<10).map { "node/\($0)" })
}

@Test func looksPastTheFirstTenForOpenPharmaciesAndLeavesOutUnknownHours() {
    guard case .found(let results) = find(openOnly: true) else { return #expect(Bool(false)) }
    #expect(results.count == 10)
    #expect(results.allSatisfy { $0.hours.status == .open })
}

@Test func tellsOutsideFinlandApartFromNothingOpen() {
    #expect(find(from: Coordinates(lat: 52.5, lon: 13.4), openOnly: false) == .outsideCoverage)
    #expect(find(in: Array(pharmacies.prefix(2)), openOnly: true) == .found([]))
}
