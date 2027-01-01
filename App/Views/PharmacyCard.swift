import MapKit
import PharmacyCore
import SwiftUI

struct PharmacyCard: View {
    let result: PharmacyResult
    /// Position in the list, matching the number on the map.
    let number: Int
    var badge: LocalizedStringResource?
    var onShowOnMap: (() -> Void)?

    @State private var showsNumber = false
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var pharmacy: Pharmacy { result.pharmacy }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            details
            actions
        }
        // Without this the list can make the row a line too short and cut off text.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
        .alert(Text(.cannotCall), isPresented: $showsNumber) {
            Button(role: .cancel) {} label: { Text(.ok) }
        } message: {
            Text(verbatim: pharmacy.phone ?? "")
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let badge {
                Text(badge).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
            layout {
                Text(verbatim: "\(number). \(pharmacy.displayName)")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: distanceText(result.metres))
                    .monospacedDigit()
                    .layoutPriority(1)
            }
            .font(badge == nil ? .headline : .title3.bold())
            if let address = pharmacy.address {
                Text(verbatim: address).font(.subheadline).foregroundStyle(.subtleText)
            }
            HoursLine(hours: result.hours).padding(.top, 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("pharmacy")
    }

    private var actions: some View {
        // Icons keep the row on one line. Large text gets full-width buttons with words instead.
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            button(.directions, icon: "arrow.triangle.turn.up.right.diamond.fill", showsText: true) {
                pharmacy.mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
            }
            .foregroundStyle(.onAccent)
            .buttonStyle(.borderedProminent)
            Group {
                if let url = pharmacy.phoneURL {
                    button(.call, icon: "phone", showsText: isLarge) {
                        openURL(url) { accepted in showsNumber = !accepted }
                    }
                }
                if let url = pharmacy.websiteURL {
                    button(.website, icon: "safari", showsText: isLarge) { openURL(url) }
                }
                if let onShowOnMap {
                    button(.showOnMap, icon: "map", showsText: isLarge, action: onShowOnMap)
                }
            }
            .buttonStyle(.bordered)
        }
        .buttonBorderShape(.capsule)
    }

    private func button(
        _ title: LocalizedStringResource, icon: String, showsText: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                if showsText { Text(title).fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true) }
            }
            .frame(minWidth: 28, maxWidth: showsText ? .infinity : nil, minHeight: 32)
        }
        .accessibilityLabel(Text(.actionFor(title.string, pharmacy.displayName)))
    }
}

extension Pharmacy {
    /// Only the destination. Apple Maps works out the start itself.
    var mapItem: MKMapItem {
        let item = MKMapItem(location: CLLocation(latitude: lat, longitude: lon), address: nil)
        item.name = displayName
        return item
    }
}

struct HoursLine: View {
    let hours: HoursInfo
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                let status = Text(status).fontWeight(.semibold).foregroundStyle(colour)
                if let times, !typeSize.isAccessibilitySize { Text("\(status) · \(times)") } else { status }
            } icon: {
                Image(systemName: icon).foregroundStyle(colour)
            }
            .labelIconToTitleSpacing(6)
            // Large text needs the whole width, or the closing time is cut off.
            if let times, typeSize.isAccessibilitySize {
                Text(verbatim: times)
            }
            if hours.holidayUncertain {
                Text(.holiday).font(.footnote).foregroundStyle(.subtleText)
            }
        }
        .font(.subheadline)
    }

    private var status: LocalizedStringResource {
        switch hours.status {
        case .open: .statusOpen
        case .closed: .statusClosed
        case .unknown: .hoursUnknown
        }
    }

    private var icon: String {
        switch hours.status {
        case .open: "checkmark.circle.fill"
        case .closed: "xmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }

    private var colour: Color {
        switch hours.status {
        case .open: .statusOpen
        case .closed: .statusClosed
        case .unknown: .subtleText
        }
    }

    private var times: String? {
        guard let today = hours.today else { return nil }
        if today.isEmpty { return hours.holidayUncertain ? nil : LocalizedStringResource.closedToday.string }
        // Word joiners keep "08:00–21:00" on one line, except where it may not fit on one.
        let dash = typeSize.isAccessibilitySize ? "–" : "\u{2060}–\u{2060}"
        let text = today.map { $0.from + dash + $0.to }.joined(separator: ", ")
        return (hours.holidayUncertain ? LocalizedStringResource.usualHours(text) : .hoursToday(text)).string
    }
}
