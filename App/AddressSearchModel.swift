import Foundation
import Observation

/// Suggestions for the text in the search field. The text is never stored or logged.
@Observable
final class AddressSearchModel {
    enum State: Equatable {
        case idle, loading, failed, limited
        case ready([AddressSuggestion])
    }

    static let minimumLength = 3
    static let maximumLength = 100
    static let maximumSuggestions = 8

    var query = "" {
        didSet { if query != oldValue { search(after: .milliseconds(300)) } }
    }
    private(set) var state = State.idle

    private let service: any AddressSearching
    private var task: Task<Void, Never>?

    init(service: any AddressSearching) {
        self.service = service
    }

    func retry() {
        search(after: .zero)
    }

    /// The best suggestion, for when Return is pressed. Waits if the search is still running.
    func best() async -> AddressSuggestion? {
        let text = query
        await task?.value
        guard query == text, case .ready(let found) = state else { return nil }
        return found.first
    }

    private func search(after delay: Duration) {
        task?.cancel()
        let text = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maximumLength))
        guard text.count >= Self.minimumLength else {
            state = .idle
            return
        }
        state = .loading
        task = Task {
            try? await Task.sleep(for: delay)
            if Task.isCancelled { return }
            let result = await service.suggestions(for: text)
            if Task.isCancelled { return }
            state = switch result {
            case .success(let found): .ready(Self.withoutDuplicates(found))
            case .failure(.limited): .limited
            case .failure(.failed): .failed
            }
        }
    }

    /// MapKit can return the same address more than once. Keep the best-ranked.
    static func withoutDuplicates(_ suggestions: [AddressSuggestion]) -> [AddressSuggestion] {
        var seen: Set<String> = []
        return Array(suggestions.filter { seen.insert($0.label.lowercased()).inserted }.prefix(maximumSuggestions))
    }
}
