import Foundation
import Testing
@testable import PharmacyCore

private func pharmacy(_ fields: String) throws -> Pharmacy {
    try JSONDecoder().decode(Pharmacy.self, from: Data(#"{"id":"node/1","lat":60,"lon":25\#(fields)}"#.utf8))
}

@Test func onlyIdAndPositionAreNeeded() throws {
    let bare = try pharmacy("")
    #expect(bare.name == nil && bare.address == nil && bare.phoneURL == nil && bare.websiteURL == nil)
}

@Test func buildsAnAddressFromWhatIsKnown() throws {
    #expect(try pharmacy(#","street":"Kampinkuja 2","postcode":"00100","city":"Helsinki""#).address == "Kampinkuja 2, 00100 Helsinki")
    #expect(try pharmacy(#","city":"Helsinki""#).address == "Helsinki")
    #expect(try pharmacy(#","street":"Kampinkuja 2""#).address == "Kampinkuja 2")
}

@Test func linksAreSafeToOpen() throws {
    #expect(try pharmacy(#","phone":"+358 9 123 4567""#).phoneURL?.absoluteString == "tel:+35891234567")
    #expect(try pharmacy(#","website":"https://example.fi/a""#).websiteURL != nil)
    #expect(try pharmacy(#","website":"javascript:alert(1)""#).websiteURL == nil)
    #expect(try pharmacy(#","website":"tel:112""#).websiteURL == nil)
}
