import CoreLocation
import Foundation

/// Current weather from Open-Meteo (free, no key) and the place name from Apple's geocoder.
@MainActor
final class WeatherService: ObservableObject {
    @Published var temperature: Double?
    @Published var code: Int?
    @Published var isDay = true
    @Published var place = ""
    @Published var failed = false

    private var lastWeather = Date.distantPast
    private var lastPlace = Date.distantPast
    private var lastMetric = true

    func update(for location: CLLocation, metric: Bool) async {
        let now = Date()
        if now.timeIntervalSince(lastWeather) > 15 * 60 || metric != lastMetric {
            lastWeather = now
            lastMetric = metric
            await fetchWeather(location, metric: metric)
        }
        if now.timeIntervalSince(lastPlace) > 5 * 60 {
            lastPlace = now
            await fetchPlace(location)
        }
    }

    func refreshSoon() { lastWeather = .distantPast }

    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let weather_code: Int
            let is_day: Int
        }
        let current: Current
    }

    private func fetchWeather(_ location: CLLocation, metric: Bool) async {
        let c = location.coordinate
        var s = "https://api.open-meteo.com/v1/forecast?latitude=\(c.latitude)&longitude=\(c.longitude)"
        s += "&current=temperature_2m,weather_code,is_day&timezone=auto"
        if !metric { s += "&temperature_unit=fahrenheit" }
        guard let url = URL(string: s) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let r = try JSONDecoder().decode(Response.self, from: data)
            temperature = r.current.temperature_2m
            code = r.current.weather_code
            isDay = r.current.is_day == 1
            failed = false
        } catch {
            failed = temperature == nil
            lastWeather = Date().addingTimeInterval(-14 * 60)   // try again in a minute
        }
    }

    private func fetchPlace(_ location: CLLocation) async {
        do {
            let marks = try await CLGeocoder().reverseGeocodeLocation(location)
            if let m = marks.first {
                place = [m.locality ?? m.subLocality, m.administrativeArea ?? m.country]
                    .compactMap { $0 }
                    .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                    .joined(separator: ", ")
            }
        } catch {
            lastPlace = Date().addingTimeInterval(-4 * 60)
        }
    }

    /// Text and SF Symbol for a WMO weather code.
    var condition: (text: String, symbol: String) {
        guard let code else { return ("", "cloud") }
        switch code {
        case 0: return ("Clear", isDay ? "sun.max.fill" : "moon.stars.fill")
        case 1: return ("Mostly Clear", isDay ? "sun.max.fill" : "moon.fill")
        case 2: return ("Partly Cloudy", isDay ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: return ("Cloudy", "cloud.fill")
        case 45, 48: return ("Fog", "cloud.fog.fill")
        case 51...57: return ("Drizzle", "cloud.drizzle.fill")
        case 61...67: return ("Rain", "cloud.rain.fill")
        case 71...77: return ("Snow", "cloud.snow.fill")
        case 80...82: return ("Showers", "cloud.heavyrain.fill")
        case 85, 86: return ("Snow Showers", "cloud.snow.fill")
        case 95...99: return ("Thunderstorm", "cloud.bolt.rain.fill")
        default: return ("Cloudy", "cloud.fill")
        }
    }
}
