import Foundation
import PharmacyCore

/// Everything that depends on the outside world, so that tests can replace it.
struct Services {
    var now: () -> Date
    var location: any LocationProviding
    var addresses: any AddressSearching
    var network: any NetworkStatus
    var loadData: () async throws -> PharmacyData
    /// Newer data, if there is any.
    var refreshData: (PharmacyData, Date) async -> PharmacyData?

    /// The weekly OpenStreetMap snapshot kept in the web app's repository.
    static let dataURL = URL(string: "https://raw.githubusercontent.com/retris/p_web/main/public/data/pharmacies.json")!

    static var current: Services {
        #if DEBUG
        if let scenario = TestScenario.fromEnvironment { return scenario.services }
        #endif
        return live
    }

    private static var live: Services {
        let store = SnapshotStore(
            bundled: Bundle.main.url(forResource: "pharmacies", withExtension: "json")!,
            remote: dataURL,
            directory: URL.cachesDirectory.appending(path: "Data")
        ) { url in
            let configuration = URLSessionConfiguration.ephemeral
            configuration.httpShouldSetCookies = false
            configuration.timeoutIntervalForRequest = 20
            let session = URLSession(configuration: configuration)
            defer { session.finishTasksAndInvalidate() }
            let (data, response) = try await session.data(from: url)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return Services(
            now: { Date() },
            location: DeviceLocationProvider(),
            addresses: MapKitAddressSearch(),
            network: NetworkMonitor(),
            loadData: { try await store.load() },
            refreshData: { await store.refresh(current: $0, now: $1) }
        )
    }
}
