#if DEBUG
import Foundation
import PharmacyCore

/// Replaces the outside world in UI tests. The test passes it as JSON in the launch environment.
struct TestScenario: Codable {
    struct Position: Codable {
        var lat = 0.0
        var lon = 0.0
        var accuracy = 10.0
        /// "denied", "restricted", "unavailable", "timeout" or "never".
        var failure: String?
    }

    struct Address: Codable {
        var title: String
        var subtitle: String
        var lat: Double
        var lon: Double
    }

    var now: Date
    /// One per tap; the last one is repeated.
    var positions: [Position] = []
    var addresses: [Address] = []
    /// Exact searches that fail the first time.
    var failOnce: [String] = []
    var isOnline = true
    var dataFailsOnce = false
    /// The contents of a pharmacies.json.
    var pharmacies: String

    static var fromEnvironment: TestScenario? {
        guard let json = ProcessInfo.processInfo.environment["TEST_SCENARIO"] else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try! decoder.decode(TestScenario.self, from: Data(json.utf8))
    }

    var services: Services {
        var dataFails = dataFailsOnce
        return Services(
            now: { now },
            location: ScriptedLocation(positions: positions),
            addresses: ScriptedSearch(addresses: addresses, failOnce: Set(failOnce)),
            network: FixedNetwork(isOnline: isOnline),
            loadData: {
                if dataFails {
                    dataFails = false
                    throw PharmacyData.Invalid()
                }
                return try PharmacyData(json: Data(pharmacies.utf8))
            },
            refreshData: { _, _ in nil }
        )
    }

    private struct FixedNetwork: NetworkStatus { let isOnline: Bool }

    private final class ScriptedLocation: LocationProviding {
        private var positions: [Position]

        init(positions: [Position]) { self.positions = positions }

        func currentLocation() async -> Result<DeviceLocation, LocationFailure> {
            let next = positions.count > 1 ? positions.removeFirst() : positions[0]
            switch next.failure {
            case "denied": return .failure(.denied)
            case "restricted": return .failure(.restricted)
            case "unavailable": return .failure(.unavailable)
            case "timeout": return .failure(.timeout)
            case "never":
                try? await Task.sleep(for: .seconds(3600))
                return .failure(.timeout)
            default:
                return .success(DeviceLocation(
                    coordinates: Coordinates(lat: next.lat, lon: next.lon), accuracy: next.accuracy, isReduced: false
                ))
            }
        }
    }

    private final class ScriptedSearch: AddressSearching {
        private let addresses: [Address]
        private var failOnce: Set<String>

        init(addresses: [Address], failOnce: Set<String>) {
            self.addresses = addresses
            self.failOnce = failOnce
        }

        func suggestions(for query: String) async -> Result<[AddressSuggestion], AddressFailure> {
            if failOnce.remove(query) != nil { return .failure(.failed) }
            return .success(addresses
                .filter { $0.title.lowercased().hasPrefix(query.lowercased()) }
                .map { AddressSuggestion(title: $0.title, subtitle: $0.subtitle) })
        }

        func position(of suggestion: AddressSuggestion) async -> Result<Coordinates, AddressFailure> {
            if failOnce.remove(suggestion.label) != nil { return .failure(.failed) }
            guard let match = addresses.first(where: { $0.title == suggestion.title && $0.subtitle == suggestion.subtitle })
            else { return .failure(.failed) }
            return .success(Coordinates(lat: match.lat, lon: match.lon))
        }
    }
}
#endif
