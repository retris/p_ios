import MapKit
import PharmacyCore

struct AddressSuggestion: Identifiable, Equatable {
    let title: String
    let subtitle: String
    /// What MapKit needs to look up the position. Missing in tests.
    var completion: MKLocalSearchCompletion?

    var id: String { "\(title)|\(subtitle)".lowercased() }

    /// "Hämeenkatu 10, Tampere": the country adds nothing in an app that covers only Finland.
    var label: String {
        let places = subtitle.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return ([title] + places.filter { !["Finland", "Suomi", ""].contains($0) }.prefix(1)).joined(separator: ", ")
    }
}

enum AddressFailure: Error {
    case failed, limited
}

protocol AddressSearching {
    func suggestions(for query: String) async -> Result<[AddressSuggestion], AddressFailure>
    func position(of suggestion: AddressSuggestion) async -> Result<Coordinates, AddressFailure>
}

struct MapKitAddressSearch: AddressSearching {
    /// Mainland Finland, the archipelago and Åland.
    static let finland = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 64.9, longitude: 25.6),
        span: MKCoordinateSpan(latitudeDelta: 11, longitudeDelta: 13)
    )

    func suggestions(for query: String) async -> Result<[AddressSuggestion], AddressFailure> {
        // A new completer each time: one that already has the same text would not answer a retry.
        await CompleterRequest(query).result()
    }

    func position(of suggestion: AddressSuggestion) async -> Result<Coordinates, AddressFailure> {
        guard let completion = suggestion.completion else { return .failure(.failed) }
        let request = MKLocalSearch.Request(completion: completion)
        request.region = Self.finland
        request.regionPriority = .required
        do {
            guard let item = try await MKLocalSearch(request: request).start().mapItems.first else { return .failure(.failed) }
            let position = item.location.coordinate
            return .success(Coordinates(lat: position.latitude, lon: position.longitude))
        } catch {
            return .failure(AddressFailure(error))
        }
    }
}

private extension AddressFailure {
    init(_ error: any Error) {
        self = (error as? MKError)?.code == .loadingThrottled ? .limited : .failed
    }
}

/// Turns one MKLocalSearchCompleter query into one answer.
private final class CompleterRequest: NSObject, MKLocalSearchCompleterDelegate {
    private let query: String
    private let completer = MKLocalSearchCompleter()
    private var continuation: CheckedContinuation<Result<[AddressSuggestion], AddressFailure>, Never>?

    init(_ query: String) {
        self.query = query
    }

    func result() async -> Result<[AddressSuggestion], AddressFailure> {
        let timer = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { finish(.failure(.failed)) }
        }
        defer { timer.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation {
                continuation = $0
                completer.delegate = self
                completer.resultTypes = .address
                completer.region = MapKitAddressSearch.finland
                completer.regionPriority = .required
                completer.queryFragment = query
                if Task.isCancelled { finish(.success([])) }
            }
        } onCancel: {
            Task { @MainActor in self.finish(.success([])) }
        }
    }

    private func finish(_ result: Result<[AddressSuggestion], AddressFailure>) {
        completer.cancel()
        continuation?.resume(returning: result)
        continuation = nil
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        finish(.success(completer.results.map {
            AddressSuggestion(title: $0.title, subtitle: $0.subtitle, completion: $0)
        }))
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        finish((error as? MKError)?.code == .placemarkNotFound ? .success([]) : .failure(AddressFailure(error)))
    }
}
