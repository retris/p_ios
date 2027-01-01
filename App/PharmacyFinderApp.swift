import SwiftUI

@main
struct PharmacyFinderApp: App {
    @State private var model = AppModel(services: .current)

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .environment(\.locale, appLocale)
        }
    }
}
