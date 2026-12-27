import SwiftUI
import UIKit

@main
struct CarDashApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var location = LocationService()
    @StateObject private var weather = WeatherService()
    @StateObject private var spotify = SpotifyController()
    @StateObject private var maps = MapController()
    @StateObject private var road = RoadInfo()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(location)
                .environmentObject(weather)
                .environmentObject(spotify)
                .environmentObject(maps)
                .environmentObject(road)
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
                        spotify.appBecameActive()
                    case .background:
                        // Navigation keeps running in the background.
                        spotify.appWentBackground()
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

        // Speed limits and cameras follow every position the map uses, real or simulated.
        let roadInfo = road
        let mapController = maps
        roadInfo.camerasEnabled = settings.cameraAlerts
        mapController.onLocation = { loc in roadInfo.update(loc) }
        roadInfo.onCameraAhead = { mapController.say("Speed camera ahead.") }
        spotify.autoStart = settings.autoStartSpotify
        spotify.configure(clientID: settings.spotifyClientID)
        location.start()
        spotify.appBecameActive()
    }
}
