import Foundation
import PharmacyCore

/// Finnish unless the user prefers English. iOS on its own would show English to everyone whose
/// language the app doesn't have, even though the project's development language is Finnish.
let appLocale: Locale = {
    for language in Locale.preferredLanguages {
        if language.hasPrefix("fi") { break }
        // British English writes dates day first, as in Finland.
        if language.hasPrefix("en") { return Locale(identifier: "en_GB") }
    }
    return Locale(identifier: "fi_FI")
}()

extension LocalizedStringResource {
    var string: String {
        var resource = self
        resource.locale = appLocale
        return String(localized: resource)
    }
}

func distanceText(_ metres: Double) -> String {
    formatDistance(metres, locale: appLocale)
}

func dateText(_ date: Date) -> String {
    date.formatted(.dateTime.day().month(.wide).year().locale(appLocale))
}

extension Pharmacy {
    var displayName: String { name ?? LocalizedStringResource.unnamed.string }
}
