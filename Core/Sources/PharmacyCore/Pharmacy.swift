import Foundation

/// One pharmacy from the OpenStreetMap snapshot. Only the id and the position are always present.
public struct Pharmacy: Codable, Identifiable, Hashable, Sendable {
    /// OpenStreetMap id, such as "node/123".
    public let id: String
    public let lat: Double
    public let lon: Double
    public var name: String?
    public var street: String?
    public var postcode: String?
    public var city: String?
    public var phone: String?
    public var website: String?
    /// Raw OpenStreetMap opening_hours value.
    public var hours: String?

    public init(id: String, lat: Double, lon: Double, name: String? = nil, hours: String? = nil) {
        self.id = id
        self.lat = lat
        self.lon = lon
        self.name = name
        self.hours = hours
    }

    public var coordinates: Coordinates { Coordinates(lat: lat, lon: lon) }

    /// "Kampinkuja 2, 00100 Helsinki", with whatever parts are known.
    public var address: String? {
        let town = [postcode, city].compactMap(\.self).joined(separator: " ")
        let parts = [street, town].compactMap(\.self).filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    public var phoneURL: URL? {
        guard let phone else { return nil }
        let digits = phone.filter { $0.isASCII && ($0.isNumber || $0 == "+") }
        return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
    }

    /// Only web links: the data is editable by anyone, so other schemes are ignored.
    public var websiteURL: URL? {
        guard let website, let url = URL(string: website), ["http", "https"].contains(url.scheme?.lowercased()),
              url.host() != nil else { return nil }
        return url
    }
}

public struct PharmacyData: Codable, Sendable {
    public let source: String
    public let licence: String
    /// When OpenStreetMap had this data, not when it was downloaded.
    public let updatedAt: Date
    public let pharmacies: [Pharmacy]

    public struct Invalid: Error {
        public init() {}
    }

    public init(json: Data) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self = try decoder.decode(Self.self, from: json)
        guard !pharmacies.isEmpty,
              pharmacies.allSatisfy({ (-90...90).contains($0.lat) && (-180...180).contains($0.lon) }),
              Set(pharmacies.map(\.id)).count == pharmacies.count
        else { throw Invalid() }
    }

    public func isOld(at now: Date) -> Bool {
        now.timeIntervalSince(updatedAt) > 30 * 86_400
    }
}
