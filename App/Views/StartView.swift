import SwiftUI

struct StartView: View {
    let model: AppModel
    let onSearch: () -> Void
    let onPrivacy: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "cross.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                Text(.intro)
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)

                Button { Task { await model.locate() } } label: {
                    HStack {
                        if model.location == .locating {
                            ProgressView()
                        } else {
                            Image(systemName: "location.fill")
                        }
                        Text(model.location == .locating ? .locating : .useLocation)
                    }
                    .frame(maxWidth: .infinity)
                }
                .foregroundStyle(.onAccent)
                .buttonStyle(.borderedProminent)
                .disabled(model.location == .locating)
                .controlSize(.large)

                StatusNotices(model: model, onSearch: onSearch)
                    .padding()
                    .background(.fill.quaternary, in: .rect(cornerRadius: 16))

                VStack(spacing: 4) {
                    Text(.privacyShort)
                        .foregroundStyle(.subtleText)
                    Button(action: onPrivacy) { Text(.privacyMore).frame(minHeight: 44) }
                }
                .font(.footnote)
                .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
    }
}
