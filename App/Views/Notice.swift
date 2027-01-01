import SwiftUI

/// A message with an optional way forward. The icon and text carry the meaning, not the colour.
struct Notice<Actions: View>: View {
    var icon = "info.circle"
    let text: LocalizedStringResource
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label { Text(text) } icon: { Image(systemName: icon).foregroundStyle(.tint) }
            actions
                .buttonStyle(.bordered)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Notice where Actions == EmptyView {
    init(icon: String = "info.circle", text: LocalizedStringResource) {
        self.init(icon: icon, text: text) { EmptyView() }
    }
}
