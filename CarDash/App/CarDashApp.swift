import SwiftUI
import UIKit

@main
struct CarDashApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var location = LocationService()
    @StateObject private var weather = WeatherService()
    @StateObject private var spotify = SpotifyController()
    @StateObject private var maps = MapController()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(location)
                .environmentObject(weather)
                .environmentObject(spotify)
                .environmentObject(maps)
                .onAppear(perform: start)
                .onOpenURL { url in _ = spotify.handle(url: url) }
                .onReceive(location.$location) { loc in
                    guard let loc else { return }
                    Task { await weather.update(for: loc, metric: settings.useMetric) }
                }
                .onChange(of: phase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        UIApplication.shared.isIdleTimerDisabled = true
                        spotify.connect()
                    case .background:
                        // Spotify asks apps to let go when they leave the screen.
                        // Navigation keeps running in the background.
                        spotify.disconnect()
                    default:
                        break
                    }
                }
        }
    }

    private func start() {
        UIApplication.shared.isIdleTimerDisabled = true
        UIDevice.current.isBatteryMonitoringEnabled = true
        maps.simulate = settings.simulateDriving
        maps.useMetric = settings.useMetric
        maps.voiceOn = settings.voiceGuidance
        maps.attach(location)
        spotify.configure(clientID: settings.spotifyClientID)
        location.start()
        spotify.connect()
    }
}
