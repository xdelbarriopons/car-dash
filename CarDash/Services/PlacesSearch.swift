import CoreLocation
import Foundation

/// Destination search with Google's Places API (New) autocomplete.
@MainActor
final class PlacesSearch: ObservableObject {
    @Published var results: [SavedPlace] = []
    @Published var error: String?
    @Published var searching = false

    private var task: Task<Void, Never>?

    func search(_ text: String, key: String, near location: CLLocation?) {
        task?.cancel()
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            results = []
            error = nil
            searching = false
            return
        }
        searching = true
        task = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)   // wait for typing to pause
            if Task.isCancelled { return }
            do {
                let found = try await Self.autocomplete(query, key: key, near: location)
                if Task.isCancelled { return }
                self.results = found
                self.error = found.isEmpty ? "No places found." : nil
            } catch {
                if Task.isCancelled { return }
                self.error = error.localizedDescription
            }
            self.searching = false
        }
    }

    private struct Response: Decodable {
        struct Text: Decodable { let text: String }
        struct Format: Decodable { let mainText: Text; let secondaryText: Text? }
        struct Prediction: Decodable { let placeId: String; let text: Text?; let structuredFormat: Format? }
        struct Suggestion: Decodable { let placePrediction: Prediction? }
        let suggestions: [Suggestion]?
    }

    private struct APIError: Decodable {
        struct Body: Decodable { let message: String }
        let error: Body
    }

    struct SearchError: LocalizedError {
        let errorDescription: String?
    }

    nonisolated static func autocomplete(_ query: String, key: String, near location: CLLocation?) async throws -> [SavedPlace] {
        var request = URLRequest(url: URL(string: "https://places.googleapis.com/v1/places:autocomplete")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "X-Goog-Api-Key")
        // Lets a key restricted to this iOS app work for web requests too.
        request.setValue(Bundle.main.bundleIdentifier ?? "", forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        var body: [String: Any] = ["input": query]
        if let c = location?.coordinate {
            body["locationBias"] = ["circle": ["center": ["latitude": c.latitude, "longitude": c.longitude],
                                               "radius": 50000.0]]
            body["origin"] = ["latitude": c.latitude, "longitude": c.longitude]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let message = (try? JSONDecoder().decode(APIError.self, from: data))?.error.message
            throw SearchError(errorDescription: message ?? "Google search failed (HTTP \(http.statusCode)).")
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        return (decoded.suggestions ?? []).compactMap { s in
            guard let p = s.placePrediction else { return nil }
            let title = p.structuredFormat?.mainText.text ?? p.text?.text ?? "Place"
            let subtitle = p.structuredFormat?.secondaryText?.text ?? ""
            return SavedPlace(placeID: p.placeId, title: title, subtitle: subtitle)
        }
    }
}
