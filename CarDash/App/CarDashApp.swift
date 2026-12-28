import SwiftUI
import UIKit

/// Keeps Car Dash sideways, except for the moment iOS needs it upright (the Contacts permission sheet).
final class AppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var orientations: UIInterfaceOrientationMask = .landscape

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        MainActor.assumeIsolated { Self.orientations }
    }

    /// Turns the app upright (portrait) or back to sideways (landscape).
    @MainActor static func lock(_ mask: UIInterfaceOrientationMask) {
        orientations = mask
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        }
    }
}

@main
struct CarDashApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings = AppSettings()
    @StateObject private var location = LocationService()
    @StateObject private var spotify = SpotifyController()
    @StateObject private var maps = MapController()
    @StateObject private var road = RoadInfo()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(location)
                .environmentObject(spotify)
                .environmentObject(maps)
                .environmentObject(road)
                .onAppear(perform: start)
                .onOpenURL { url in _ = spotify.handle(url: url) }
                .preferredColorScheme(.light)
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
        maps.appearance = settings.mapAppearance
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
