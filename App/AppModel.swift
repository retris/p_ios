import Foundation
import Observation
import PharmacyCore

/// Where to search from. Held in memory only: never stored, logged or sent to a server of ours.
struct Origin: Equatable {
    enum Source: Equatable {
        case device(accuracy: Double, isApproximate: Bool)
        case address(label: String)
    }

    /// Changes with every search, so a repeated search also starts from the top of the list.
    let id = UUID()
    let coordinates: Coordinates
    let source: Source
}

@Observable
final class AppModel {
    enum DataState {
        case loading, failed
        case ready(PharmacyData)
    }

    enum LocationState: Equatable {
        case idle, locating
        case failed(LocationFailure)
    }

    private static let lowAccuracy = 1_000.0

    private(set) var data = DataState.loading
    private(set) var location = LocationState.idle
    private(set) var isResolvingAddress = false
    /// The suggestion whose position could not be found, kept so that it can be tried again.
    private(set) var failedSuggestion: AddressSuggestion?
    private(set) var origin: Origin?
    private(set) var nearest: Nearest?
    private(set) var now: Date
    var openOnly = false {
        didSet { update() }
    }

    let search: AddressSearchModel
    private let services: Services
    /// Newer data waits for the next search, so results don't change while they are being read.
    private var pendingData: PharmacyData?
    /// Only the latest request counts: an address picked while locating wins over a late position.
    private var request = 0

    var isOnline: Bool { services.network.isOnline }
    var results: [PharmacyResult] {
        if case .found(let results) = nearest { results } else { [] }
    }

    init(services: Services) {
        self.services = services
        now = services.now()
        search = AddressSearchModel(service: services.addresses)
    }

    func loadData() async {
        data = .loading
        do {
            data = .ready(try await services.loadData())
            update()
            await refreshData()
        } catch {
            data = .failed
        }
    }

    func refreshData() async {
        guard case .ready(let current) = data, let newer = await services.refreshData(pendingData ?? current, now) else { return }
        pendingData = newer
        if origin == nil { usePendingData() }
    }

    func updateClock() {
        now = services.now()
        update()
    }

    func locate() async {
        guard location != .locating else { return }
        let id = beginRequest()
        location = .locating
        let result = await services.location.currentLocation()
        guard id == request else { return }
        switch result {
        case .success(let found):
            location = .idle
            setOrigin(Origin(coordinates: found.coordinates, source: .device(
                accuracy: found.accuracy, isApproximate: found.isReduced || found.accuracy > Self.lowAccuracy
            )))
        case .failure(let reason):
            location = .failed(reason)
        }
    }

    func choose(_ suggestion: AddressSuggestion) async {
        let id = beginRequest()
        location = .idle
        isResolvingAddress = true
        let result = await services.addresses.position(of: suggestion)
        guard id == request else { return }
        isResolvingAddress = false
        switch result {
        case .success(let coordinates):
            setOrigin(Origin(coordinates: coordinates, source: .address(label: suggestion.label)))
        case .failure:
            failedSuggestion = suggestion
        }
    }

    private func beginRequest() -> Int {
        request += 1
        failedSuggestion = nil
        isResolvingAddress = false
        return request
    }

    private func setOrigin(_ origin: Origin) {
        self.origin = origin
        now = services.now()
        usePendingData()
        update()
    }

    private func usePendingData() {
        if let pendingData { data = .ready(pendingData) }
        pendingData = nil
    }

    private func update() {
        guard let origin, case .ready(let data) = data else { return }
        nearest = Nearest.find(from: origin.coordinates, in: data.pharmacies, at: now, openOnly: openOnly)
    }
}
