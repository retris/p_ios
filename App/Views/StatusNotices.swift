import SwiftUI

/// Problems with the connection, the data, the location or the address, each with a way forward.
struct StatusNotices: View {
    let model: AppModel
    let onSearch: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        if !model.isOnline {
            Notice(icon: "wifi.slash", text: .offline)
        }
        switch model.data {
        case .loading:
            if model.origin != nil { HStack { ProgressView(); Text(.loadingData) } }
        case .failed:
            Notice(icon: "exclamationmark.triangle", text: .dataFailed) {
                Button { Task { await model.loadData() } } label: { Text(.retry) }
            }
        case .ready(let data):
            if data.isOld(at: model.now) {
                Notice(icon: "calendar.badge.exclamationmark", text: .dataOld(dateText(data.updatedAt)))
            }
        }
        if case .failed(let reason) = model.location {
            Notice(icon: "location.slash", text: reason.message) {
                switch reason {
                case .denied:
                    Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: { Text(.openSettings) }
                case .unavailable, .timeout:
                    Button { Task { await model.locate() } } label: { Text(.retry) }
                case .restricted:
                    EmptyView()
                }
                Button(action: onSearch) { Text(.addressLabel) }
            }
        }
        if model.isResolvingAddress {
            HStack { ProgressView(); Text(.addressSearching) }
        }
        if let suggestion = model.failedSuggestion {
            Notice(icon: "exclamationmark.triangle", text: .addressFailed) {
                Button { Task { await model.choose(suggestion) } } label: { Text(.retry) }
            }
        }
    }
}

private extension LocationFailure {
    @MainActor var message: LocalizedStringResource {
        switch self {
        case .denied: .denied
        case .restricted: .restricted
        case .unavailable: .unavailable
        case .timeout: .timeout
        }
    }
}
