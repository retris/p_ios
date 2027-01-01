import SwiftUI

/// Covers the screen while the search field is active.
struct AddressSuggestionsView: View {
    let model: AppModel
    let onChoose: (AddressSuggestion) -> Void

    var body: some View {
        List {
            if !model.isOnline {
                Notice(icon: "wifi.slash", text: .addressOffline)
            } else {
                switch model.search.state {
                case .idle:
                    Text(.addressHint).foregroundStyle(.subtleText)
                case .loading:
                    HStack(spacing: 12) { ProgressView(); Text(.addressSearching) }
                case .ready([]):
                    Notice(icon: "magnifyingglass", text: .addressEmpty)
                case .ready(let suggestions):
                    ForEach(suggestions) { suggestion in
                        Button { onChoose(suggestion) } label: { row(suggestion) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("suggestion")
                    }
                case .failed:
                    Notice(icon: "exclamationmark.triangle", text: .addressFailed) { retryButton }
                case .limited:
                    Notice(icon: "hourglass", text: .addressLimited) { retryButton }
                }
            }
        }
        .listStyle(.plain)
        .background(Color(.systemBackground))
        .onChange(of: model.search.state) { _, state in
            if case .ready(let found) = state, found.isEmpty {
                AccessibilityNotification.Announcement(LocalizedStringResource.addressEmpty.string).post()
            }
        }
    }

    private var retryButton: some View {
        Button { model.search.retry() } label: { Text(.retry) }
    }

    private func row(_ suggestion: AddressSuggestion) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.circle").foregroundStyle(.tint).accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(suggestion.title)
                if !suggestion.subtitle.isEmpty {
                    Text(suggestion.subtitle).font(.subheadline).foregroundStyle(.subtleText)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
