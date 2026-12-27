import CoreLocation
import Foundation
import Security

/// Small wrapper around the iPhone Keychain, so API keys and tokens are never
/// stored in plain files or in the app's code.
enum Keychain {
    private static let service = "CarDash"

    static func get(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func set(_ key: String, _ value: String?) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(base as CFDictionary)
        guard let value, !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
}

struct Favourite: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var number: String
}

struct RecentCall: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String?
    var number: String
    var date: Date
}

struct SavedPlace: Codable, Identifiable, Hashable {
    var title: String
    var subtitle: String
    var latitude: Double
    var longitude: Double

    var id: String { "\(latitude),\(longitude)" }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

@MainActor
final class AppSettings: ObservableObject {
    @Published var spotifyClientID: String {
        didSet { Keychain.set("spotifyClientID", spotifyClientID) }
    }
    @Published var useMetric: Bool {
        didSet { UserDefaults.standard.set(useMetric, forKey: "useMetric") }
    }
    @Published var autoStartSpotify: Bool {
        didSet { UserDefaults.standard.set(autoStartSpotify, forKey: "autoStartSpotify") }
    }
    @Published var showSpeedLimit: Bool {
        didSet { UserDefaults.standard.set(showSpeedLimit, forKey: "showSpeedLimit") }
    }
    @Published var cameraAlerts: Bool {
        didSet { UserDefaults.standard.set(cameraAlerts, forKey: "cameraAlerts") }
    }
    @Published var voiceGuidance: Bool {
        didSet { UserDefaults.standard.set(voiceGuidance, forKey: "voiceGuidance") }
    }
    /// "artwork" (blurred cover of the song playing), "graphite" or "black".
    @Published var wallpaper: String {
        didSet { UserDefaults.standard.set(wallpaper, forKey: "wallpaper") }
    }
    @Published var mapAppearance: String {
        didSet { UserDefaults.standard.set(mapAppearance, forKey: "mapAppearance") }
    }
    @Published var simulateDriving: Bool {
        didSet { UserDefaults.standard.set(simulateDriving, forKey: "simulateDriving") }
    }
    @Published var favourites: [Favourite] {
        didSet { Self.save(favourites, "favourites") }
    }
    @Published var recents: [RecentCall] {
        didSet { Self.save(recents, "recents") }
    }
    @Published var recentPlaces: [SavedPlace] {
        didSet { Self.save(recentPlaces, "recentPlaces") }
    }

    init() {
        let d = UserDefaults.standard
        spotifyClientID = Keychain.get("spotifyClientID") ?? ""
        useMetric = d.object(forKey: "useMetric") as? Bool ?? true
        autoStartSpotify = d.object(forKey: "autoStartSpotify") as? Bool ?? true
        showSpeedLimit = d.object(forKey: "showSpeedLimit") as? Bool ?? true
        cameraAlerts = d.object(forKey: "cameraAlerts") as? Bool ?? true
        voiceGuidance = d.object(forKey: "voiceGuidance") as? Bool ?? true
        simulateDriving = d.bool(forKey: "simulateDriving")
        mapAppearance = d.string(forKey: "mapAppearance") ?? "auto"
        wallpaper = d.string(forKey: "wallpaper") ?? "artwork"
        favourites = Self.load("favourites") ?? []
        recents = Self.load("recents") ?? []
        recentPlaces = Self.load("recentPlaces") ?? []
    }

    func logCall(number: String, name: String?) {
        recents.insert(RecentCall(name: name, number: number, date: Date()), at: 0)
        if recents.count > 40 { recents.removeLast(recents.count - 40) }
    }

    func remember(_ place: SavedPlace) {
        recentPlaces.removeAll { $0.id == place.id }
        recentPlaces.insert(place, at: 0)
        if recentPlaces.count > 8 { recentPlaces.removeLast(recentPlaces.count - 8) }
    }

    /// Name saved for a number, if it is one of the favourites.
    func name(for number: String) -> String? {
        let digits = PhoneNumber.digits(number)
        return favourites.first { PhoneNumber.digits($0.number) == digits }?.name
    }

    private static func save<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

enum PhoneNumber {
    static func digits(_ s: String) -> String {
        s.filter { "0123456789+*#".contains($0) }
    }
}
