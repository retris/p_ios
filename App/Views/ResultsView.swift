import PharmacyCore
import SwiftUI

struct ResultsView: View {
    enum Mode { case list, map }

    @Bindable var model: AppModel
    let onSearch: () -> Void
    @State private var mode = Mode.list
    @State private var selectedID: String?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Room for the list and the map next to each other.
    private var isWide: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if isWide {
                HStack(spacing: 0) {
                    list.frame(width: 400)
                    if !model.results.isEmpty { map.ignoresSafeArea(edges: [.bottom, .trailing]) }
                }
            } else if mode == .map, !model.results.isEmpty {
                map.safeAreaInset(edge: .bottom) { selectedCard }
            } else {
                list
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { controls }
        .onChange(of: model.origin?.id) { selectedID = nil }
        .onChange(of: model.results.first?.id, initial: true) { announceNearest() }
    }

    private var controls: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            if !isWide {
                Picker(selection: $mode) {
                    Text(.list).tag(Mode.list)
                    Text(.map).tag(Mode.map)
                } label: { Text(.view) }
                .pickerStyle(.segmented)
                .controlSize(.large)
            }
            Toggle(isOn: $model.openOnly) {
                Label { Text(.openNow) } icon: { Image(systemName: model.openOnly ? "checkmark" : "clock") }
                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            }
            .toggleStyle(.button)
            .buttonStyle(.bordered)
            .controlSize(.large)
            if isWide { Spacer() }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        // Leaves room for the results at the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(Color(.systemGroupedBackground))
    }

    private var list: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    header
                    StatusNotices(model: model, onSearch: onSearch)
                    if model.nearest == .outsideCoverage {
                        Notice(icon: "map", text: .outsideFinland)
                    } else if model.nearest == .found([]) {
                        Notice(icon: "clock.badge.questionmark", text: .noneOpen) {
                            Button { model.openOnly = false } label: { Text(.showAll) }
                        }
                    }
                }
                ForEach(Array(model.results.enumerated()), id: \.element.id) { index, result in
                    Section {
                        PharmacyCard(
                            result: result, number: index + 1,
                            badge: index == 0 ? (model.openOnly ? .nearestOpen : .nearest) : nil,
                            onShowOnMap: {
                                selectedID = result.id
                                mode = .map
                            }
                        )
                        .listRowBackground(rowBackground(result, isNearest: index == 0))
                    }
                }
                if case .ready(let data) = model.data, !model.results.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(.disclaimer).fontWeight(.semibold)
                            Text(.dataDate(dateText(data.updatedAt)))
                            Text(.dataCredit)
                        }
                        .font(.footnote)
                        .foregroundStyle(.subtleText)
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .listSectionSpacing(12)
            .contentMargins(.top, 12, for: .scrollContent)
            .id(model.origin?.id)
            .onChange(of: selectedID) { _, id in
                if let id, isWide { withAnimation { proxy.scrollTo(id, anchor: .center) } }
            }
        }
    }

    private func rowBackground(_ result: PharmacyResult, isNearest: Bool) -> some View {
        ZStack {
            Color(.secondarySystemGroupedBackground)
            if isNearest { Color.accentColor.opacity(0.14) }
            if isWide, result.id == selectedID { RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 3) }
        }
    }

    @ViewBuilder private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            switch model.origin?.source {
            case .address(let label): Text(.nearAddress(label)).font(.headline)
            default: Text(.nearMe).font(.headline)
            }
            if !model.results.isEmpty {
                Text(.straightLine).font(.footnote).foregroundStyle(.subtleText)
            }
        }
        if case .device(let accuracy, isApproximate: true) = model.origin?.source {
            Notice(icon: "location.magnifyingglass", text: .approximate(distanceText(accuracy)))
        }
    }

    private var map: some View {
        PharmacyMap(origin: model.origin!, results: model.results, selectedID: $selectedID)
            .overlay(alignment: .top) {
                if !model.isOnline {
                    Notice(icon: "wifi.slash", text: .offline)
                        .font(.footnote)
                        .padding(12)
                        .background(.regularMaterial, in: .rect(cornerRadius: 12))
                        .padding()
                }
            }
    }

    @ViewBuilder private var selectedCard: some View {
        if let index = model.results.firstIndex(where: { $0.id == selectedID }) {
            ViewThatFits(in: .vertical) {
                PharmacyCard(result: model.results[index], number: index + 1)
                ScrollView { PharmacyCard(result: model.results[index], number: index + 1) }
            }
            .frame(maxHeight: 340)
            .fixedSize(horizontal: false, vertical: true)
            .padding()
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }

    private func announceNearest() {
        guard let first = model.results.first else { return }
        let text = LocalizedStringResource.announceNearest(first.pharmacy.displayName, distanceText(first.metres)).string
        AccessibilityNotification.Announcement(text).post()
    }
}
