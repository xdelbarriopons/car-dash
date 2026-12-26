import CoreLocation
import GoogleMaps
import GoogleNavigation
import UIKit

/// Owns the one Google map the app uses, and Google's turn-by-turn navigation on it.
@MainActor
final class MapController: NSObject, ObservableObject, GMSMapViewDelegate, GMSNavigatorListener {
    @Published private(set) var ready = false        // an API key has been given to Google
    @Published private(set) var isGuiding = false
    @Published private(set) var destination: String?
    @Published private(set) var following = true
    @Published private(set) var overview = false
    @Published private(set) var satellite = false
    @Published private(set) var remainingTime: TimeInterval?
    @Published private(set) var remainingDistance: CLLocationDistance?
    @Published var message: String?
    var simulate = false

    private(set) var mapView: GMSMapView?
    private var hasCentered = false
    private var listening = false
    private static var givenKey: String?

    /// Google only accepts the key once per launch, so a changed key needs an app restart.
    func needsRestart(for key: String) -> Bool {
        guard let given = Self.givenKey else { return false }
        return given != key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func setup(apiKey: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, Self.givenKey == nil else { return }
        GMSServices.provideAPIKey(key)
        Self.givenKey = key
        ready = true
    }

    func makeMapView() -> GMSMapView {
        if let mapView { return mapView }
        let m = GMSMapView(options: GMSMapViewOptions())
        m.delegate = self
        m.isMyLocationEnabled = true
        m.isTrafficEnabled = true
        m.settings.compassButton = false
        m.settings.myLocationButton = false
        m.settings.rotateGestures = true
        m.settings.tiltGestures = true
        mapView = m
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.ensureTerms { _ in }
        }
        return m
    }

    // MARK: Camera

    /// Keeps the map on you while nothing else is driving the camera.
    func follow(_ location: CLLocation) {
        guard let m = mapView else { return }
        if !hasCentered {
            hasCentered = true
            m.camera = GMSCameraPosition(target: location.coordinate, zoom: 16)
        }
        if m.isNavigationEnabled {
            return  // Google's camera modes handle following
        }
        if following {
            m.animate(toLocation: location.coordinate)
        }
    }

    func recenter() {
        following = true
        overview = false
        guard let m = mapView else { return }
        if m.isNavigationEnabled {
            m.cameraMode = .following
        } else if let c = m.myLocation?.coordinate {
            m.animate(toLocation: c)
            m.animate(toZoom: 16)
        }
    }

    func toggleOverview() {
        guard let m = mapView, m.isNavigationEnabled, isGuiding else { return }
        overview.toggle()
        following = !overview
        m.cameraMode = overview ? .overview : .following
    }

    func toggleSatellite() {
        satellite.toggle()
        mapView?.mapType = satellite ? .hybrid : .normal
    }

    // MARK: Navigation

    private func ensureTerms(_ done: @escaping (Bool) -> Void) {
        if GMSNavigationServices.areTermsAndConditionsAccepted() {
            enableNavigation()
            return done(true)
        }
        let options = GMSNavigationTermsAndConditionsOptions(companyName: "Car Dash")
        GMSNavigationServices.showTermsAndConditionsDialogIfNeeded(with: options) { accepted in
            Task { @MainActor in
                if accepted { self.enableNavigation() }
                done(accepted)
            }
        }
    }

    private func enableNavigation() {
        guard let m = mapView, !m.isNavigationEnabled else { return }
        m.isNavigationEnabled = true
        m.cameraMode = .following
        // Keep Google's turn card at the top; Car Dash draws its own trip bar and buttons.
        m.settings.isNavigationFooterEnabled = false
        m.settings.isRecenterButtonEnabled = false
        if let nav = m.navigator, !listening {
            nav.add(self)
            nav.voiceGuidance = .alertsAndGuidance
            listening = true
        }
    }

    func navigate(to place: SavedPlace) {
        guard mapView != nil else { return }
        ensureTerms { accepted in
            guard accepted else {
                self.message = "Accept Google's navigation terms to get directions."
                return
            }
            self.startRoute(place)
        }
    }

    private func startRoute(_ place: SavedPlace) {
        guard let m = mapView, let nav = m.navigator,
              let waypoint = GMSNavigationWaypoint(placeID: place.placeID, title: place.title) else {
            message = "Couldn't start directions."
            return
        }
        message = "Finding the best route…"
        nav.setDestinations([waypoint]) { status in
            Task { @MainActor in
                guard status == .OK else {
                    self.message = "No route found (Google code \(status.rawValue)). Check your key has the Navigation SDK enabled."
                    return
                }
                nav.isGuidanceActive = true
                m.cameraMode = .following
                self.isGuiding = true
                self.following = true
                self.overview = false
                self.destination = place.title
                self.message = nil
                if self.simulate {
                    m.locationSimulator?.simulateLocationsAlongExistingRoute()
                }
            }
        }
    }

    func endRoute() {
        guard let m = mapView else { return }
        m.navigator?.isGuidanceActive = false
        m.navigator?.clearDestinations()
        m.locationSimulator?.stopSimulation()
        isGuiding = false
        destination = nil
        overview = false
        remainingTime = nil
        remainingDistance = nil
        recenter()
    }

    // MARK: Delegates

    nonisolated func mapView(_ mapView: GMSMapView, willMove gesture: Bool) {
        guard gesture else { return }
        Task { @MainActor in
            self.following = false
            if mapView.isNavigationEnabled { mapView.cameraMode = .free }
        }
    }

    nonisolated func navigator(_ navigator: GMSNavigator, didUpdateRemainingTime time: TimeInterval) {
        Task { @MainActor in self.remainingTime = time }
    }

    nonisolated func navigator(_ navigator: GMSNavigator, didUpdateRemainingDistance distance: CLLocationDistance) {
        Task { @MainActor in self.remainingDistance = distance }
    }

    nonisolated func navigator(_ navigator: GMSNavigator, didArriveAt waypoint: GMSNavigationWaypoint) {
        Task { @MainActor in
            self.endRoute()
            self.message = "You've arrived."
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if self.message == "You've arrived." { self.message = nil }
        }
    }
}
