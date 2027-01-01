import Foundation

public struct Coordinates: Hashable, Sendable {
    public let lat: Double
    public let lon: Double

    public init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    /// Straight-line (great-circle) distance in metres.
    public func distance(to other: Coordinates) -> Double {
        let earthRadius = 6_371_008.8
        let radians = { (degrees: Double) in degrees * .pi / 180 }
        let dLat = radians(other.lat - lat)
        let dLon = radians(other.lon - lon)
        let h = pow(sin(dLat / 2), 2) + cos(radians(lat)) * cos(radians(other.lat)) * pow(sin(dLon / 2), 2)
        return 2 * earthRadius * asin(min(1, h.squareRoot()))
    }
}

/// "350 m", "1.2 km" or "49 km", with the decimal separator of the locale.
public func formatDistance(_ metres: Double, locale: Locale) -> String {
    let rounded = (metres / 10).rounded() * 10
    if rounded < 1000 { return "\(Int(rounded))\u{a0}m" }
    let km = metres / 1000
    let digits = km < 10 ? 1 : 0
    return km.formatted(.number.precision(.fractionLength(digits)).locale(locale)) + "\u{a0}km"
}
