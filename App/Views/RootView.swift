import SwiftUI

struct RootView: View {
    let model: AppModel
    @State private var isSearching = false
    @State private var showsAbout = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var search = model.search
        NavigationStack {
            ZStack {
                if model.origin == nil {
                    StartView(model: model, onSearch: { isSearching = true }, onPrivacy: { showsAbout = true })
                } else {
                    ResultsView(model: model, onSearch: { isSearching = true })
                }
                if isSearching {
                    AddressSuggestionsView(model: model, onChoose: choose)
                }
            }
            .navigationTitle(Text(.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsAbout = true } label: { Label { Text(.about) } icon: { Image(systemName: "info.circle") } }
                }
                if model.origin != nil {
                    ToolbarItem(placement: .topBarTrailing) { locateButton }
                }
            }
            .searchable(text: $search.query, isPresented: $isSearching, prompt: Text(.addressPrompt))
            .autocorrectionDisabled()
            .onSubmit(of: .search) {
                Task { if let best = await model.search.best() { choose(best) } }
            }
        }
        .sheet(isPresented: $showsAbout) { AboutView(model: model) }
        .task { await model.loadData() }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            model.updateClock()
            await model.refreshData()
            // Keeps open and closed correct while the app stays on screen.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { model.updateClock() }
            }
        }
    }

    @ViewBuilder private var locateButton: some View {
        if model.location == .locating {
            ProgressView().accessibilityLabel(Text(.locating))
        } else {
            Button { Task { await model.locate() } } label: {
                Label { Text(.useLocation) } icon: { Image(systemName: "location") }
            }
        }
    }

    private func choose(_ suggestion: AddressSuggestion) {
        isSearching = false
        model.search.query = ""
        Task { await model.choose(suggestion) }
    }
}
