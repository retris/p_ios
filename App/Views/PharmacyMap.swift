import MapKit
import PharmacyCore
import SwiftUI

struct PharmacyMap: View {
    let origin: Origin
    let results: [PharmacyResult]
    @Binding var selectedID: String?
    @State private var camera = MapCameraPosition.automatic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Frame the closest few; zooming out to all ten hides them in rural areas.
    private static let framedResults = 5

    private struct Frame: Equatable {
        let origin: UUID
        let ids: [String]
    }

    var body: some View {
        Map(position: $camera) {
            Annotation(coordinate: origin.coordinates.location, content: { originMarker }, label: { Text(.youAreHere) })
                .annotationTitles(.hidden)
            // The nearest last, so that it stays on top where pins overlap.
            ForEach(Array(results.enumerated()).reversed(), id: \.element.id) { index, result in
                // The pin points at the place from above, so it doesn't hide the search location.
                Annotation(coordinate: result.pharmacy.coordinates.location, anchor: .bottom, content: {
                    pin(result, number: index + 1)
                }, label: { Text(verbatim: result.pharmacy.displayName) })
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapScaleView() }
        // The results also change every minute. Only move the map when the places do.
        .onChange(of: Frame(origin: origin.id, ids: results.prefix(Self.framedResults).map(\.id)), initial: true) { frameNearest() }
        .onChange(of: selectedID) { centreOnSelected() }
        .onAppear { centreOnSelected() }
    }

    private var originMarker: some View {
        Circle()
            .fill(.blue)
            .stroke(.white, lineWidth: 3)
            .frame(width: 18, height: 18)
            .shadow(radius: 2)
            .accessibilityLabel(Text(.youAreHere))
    }

    private func pin(_ result: PharmacyResult, number: Int) -> some View {
        let isSelected = result.id == selectedID
        return Button { selectedID = result.id } label: {
            Text(verbatim: "\(number)")
                .font(.system(size: isSelected ? 20 : 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: isSelected ? 40 : 30, height: isSelected ? 40 : 30)
                .background(isSelected ? .pinSelected : .pin, in: .rect(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.white, lineWidth: isSelected ? 3 : 2) }
                .background(alignment: .bottom) {
                    Rectangle().fill(.white).frame(width: 9, height: 9).rotationEffect(.degrees(45)).offset(y: 4)
                }
                .padding(.bottom, 6)
                .frame(minWidth: 44, minHeight: 44, alignment: .bottom)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(number). \(result.pharmacy.displayName)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("pin")
    }

    private func frameNearest() {
        let points = [origin.coordinates] + results.prefix(Self.framedResults).map(\.pharmacy.coordinates)
        let area = points.reduce(MKMapRect.null) { $0.union(MKMapRect(origin: MKMapPoint($1.location), size: MKMapSize())) }
        let smallest = MKMapPointsPerMeterAtLatitude(origin.coordinates.lat) * 600
        let width = max(area.width, smallest) * 1.4, height = max(area.height, smallest) * 1.4
        camera = .rect(MKMapRect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height))
    }

    private func centreOnSelected() {
        guard let selected = results.first(where: { $0.id == selectedID }) else { return }
        let camera = MapCameraPosition.region(MKCoordinateRegion(
            center: selected.pharmacy.coordinates.location, latitudinalMeters: 1_500, longitudinalMeters: 1_500
        ))
        withAnimation(reduceMotion ? nil : .default) { self.camera = camera }
    }
}

private extension Coordinates {
    var location: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}
