import CoreLocation
import PharmacyCore

struct DeviceLocation {
    var coordinates: Coordinates
    var accuracy: Double
    /// The user has turned off Precise Location for this app.
    var isReduced: Bool
}

enum LocationFailure: Error {
    case denied, restricted, unavailable, timeout
}

protocol LocationProviding {
    /// Asks for permission if needed, then for one position.
    func currentLocation() async -> Result<DeviceLocation, LocationFailure>
}

/// One position per call. Nothing is kept after it has been returned.
final class DeviceLocationProvider: NSObject, LocationProviding, CLLocationManagerDelegate {
    private static let timeout = Duration.seconds(10)
    private static let goodEnough: CLLocationAccuracy = 100

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<Result<DeviceLocation, LocationFailure>, Never>?
    private var timer: Task<Void, Never>?
    private var best: CLLocation?

    override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.delegate = self
    }

    func currentLocation() async -> Result<DeviceLocation, LocationFailure> {
        finish(.failure(.unavailable))
        return await withCheckedContinuation {
            continuation = $0
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                start()
            }
        }
    }

    /// Runs once permission is settled, so time spent reading the prompt doesn't count towards the limit.
    private func start() {
        guard continuation != nil, timer == nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: return
        case .denied: finish(.failure(.denied))
        case .restricted: finish(.failure(.restricted))
        default:
            manager.startUpdatingLocation()
            timer = Task { [weak self] in
                try? await Task.sleep(for: Self.timeout)
                guard !Task.isCancelled, let self else { return }
                // A rough position is more useful than none; the app says that it is rough.
                finish(best.map { .success(self.position($0)) } ?? .failure(.timeout))
            }
        }
    }

    private func position(_ location: CLLocation) -> DeviceLocation {
        DeviceLocation(
            coordinates: Coordinates(lat: location.coordinate.latitude, lon: location.coordinate.longitude),
            accuracy: location.horizontalAccuracy,
            isReduced: manager.accuracyAuthorization == .reducedAccuracy
        )
    }

    private func finish(_ result: Result<DeviceLocation, LocationFailure>) {
        timer?.cancel()
        timer = nil
        best = nil
        manager.stopUpdatingLocation()
        continuation?.resume(returning: result)
        continuation = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        start()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0, latest.timestamp.timeIntervalSinceNow > -60
        else { return }
        best = latest
        if latest.horizontalAccuracy <= Self.goodEnough || manager.accuracyAuthorization == .reducedAccuracy {
            finish(.success(position(latest)))
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        switch (error as? CLError)?.code {
        // Core Location keeps trying after this one.
        case .locationUnknown: break
        case .denied: finish(.failure(manager.authorizationStatus == .restricted ? .restricted : .denied))
        default: finish(.failure(.unavailable))
        }
    }
}
