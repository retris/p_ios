import SwiftUI

struct AboutView: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(.privacyShort)
                    row("map", .privacyMap)
                    row("magnifyingglass", .privacyAddress)
                    row("arrow.triangle.turn.up.right.diamond", .privacyDirections)
                    row("arrow.down.circle", .privacyData)
                } header: { Text(.privacyTitle).foregroundStyle(.subtleText) }
                Section {
                    if case .ready(let data) = model.data { Text(.dataDate(dateText(data.updatedAt))) }
                    Link(destination: URL(string: "https://www.openstreetmap.org/copyright")!) { Text(.dataCredit) }
                    Text(.dataComplete)
                    Text(.disclaimer)
                } header: { Text(.dataTitle).foregroundStyle(.subtleText) }
                Section {
                    Link(destination: URL(string: UIApplication.openSettingsURLString)!) { Text(.language) }
                } footer: { Text(.languagePath).foregroundStyle(.subtleText) }
            }
            .navigationTitle(Text(.about))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .close) { dismiss() }.accessibilityLabel(Text(.close))
                }
            }
        }
    }

    private func row(_ icon: String, _ text: LocalizedStringResource) -> some View {
        Label { Text(text) } icon: { Image(systemName: icon) }
    }
}
