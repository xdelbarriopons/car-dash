import CoreLocation
import MapKit

/// Destination search with Apple Maps (free, no key): suggestions as you type,
/// then one lookup to get the exact place.
@MainActor
final class PlacesSearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var results: [MKLocalSearchCompletion] = []
    @Published var error: String?
    @Published var searching = false

    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func search(_ text: String, near location: CLLocation?) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            completer.cancel()
            results = []
            error = nil
            searching = false
            return
        }
        if let c = location?.coordinate {
            completer.region = MKCoordinateRegion(center: c, latitudinalMeters: 80_000, longitudinalMeters: 80_000)
        }
        searching = true
        completer.queryFragment = query
    }

    /// Turns a suggestion into a place with coordinates.
    func resolve(_ completion: MKLocalSearchCompletion) async -> SavedPlace? {
        let request = MKLocalSearch.Request(completion: completion)
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let c = item.placemark.coordinate
        return SavedPlace(title: completion.title, subtitle: completion.subtitle,
                          latitude: c.latitude, longitude: c.longitude)
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated {
            self.results = completer.results
            self.searching = false
            self.error = completer.results.isEmpty ? "No places found." : nil
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        let text = error.localizedDescription
        MainActor.assumeIsolated {
            self.searching = false
            self.error = text
        }
    }
}
