import AVFoundation
import Combine
import CoreLocation
import MapKit
import UIKit

/// The dashboard map (Apple Maps, free, no key) and Car Dash's own turn-by-turn guidance
/// built on Apple's driving directions: turn card, spoken directions, rerouting and arrival time.
@MainActor
final class MapController: NSObject, ObservableObject, MKMapViewDelegate, AVSpeechSynthesizerDelegate {
    // What the screen shows
    @Published private(set) var isGuiding = false
    @Published private(set) var destination: String?
    @Published private(set) var following = true
    @Published private(set) var overview = false
    @Published private(set) var satellite = false
    @Published private(set) var remainingTime: TimeInterval?
    @Published private(set) var remainingDistance: CLLocationDistance?
    @Published private(set) var nextInstruction: String?
    @Published private(set) var nextDistance: CLLocationDistance?
    @Published private(set) var nextSymbol = "arrow.up"
    @Published var message: String?
    @Published var voiceOn = true
    /// Current speed in m/s (also during a test drive), or nil when unknown.
    @Published private(set) var speed: Double?

    /// Every position the map uses, real or simulated (speed limits and cameras listen here).
    var onLocation: ((CLLocation) -> Void)?
    private var hasCentered = false

    var simulate = false
    var useMetric = true

    /// Map colours: "auto" follows the sun where you are, or "light" / "dark".
    var appearance = "auto" { didSet { applyAppearance() } }
    private var lastAppearanceCheck = Date.distantPast

    private(set) var mapView: MKMapView?
    private var cancellables = Set<AnyCancellable>()
    private weak var locationService: LocationService?
    private var lastLocation: CLLocation?

    // Route state
    private var route: MKRoute?
    private var place: SavedPlace?
    private var points: [CLLocationCoordinate2D] = []   // the whole route line
    private var cum: [CLLocationDistance] = []          // distance along the line at each point
    private var steps: [MKRoute.Step] = []              // maneuvers, in order
    private var stepPoint: [Int] = []                   // index in `points` where each maneuver happens
    private var stepIndex = 0                           // the next maneuver
    private var progressIndex = 0                       // segment of the line we're on
    private var spoken: Set<String> = []
    private var offRouteCount = 0
    private var lastReroute = Date.distantPast
    private var lastETA = Date.distantPast
    private var etaSeconds: TimeInterval = 0
    private var etaDistance: CLLocationDistance = 1

    private let destinationPin = MKPointAnnotation()
    private let simCar = MKPointAnnotation()
    private var simTimer: Timer?
    private var simDistance: CLLocationDistance = 0
    private var simulating = false

    private let voice = AVSpeechSynthesizer()

    override init() {
        super.init()
        voice.delegate = self
    }

    func attach(_ location: LocationService) {
        guard locationService == nil else { return }
        locationService = location
        location.$location
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] loc in
                guard let self, !self.simulating else { return }
                self.handle(loc)
            }
            .store(in: &cancellables)
    }

    // MARK: Map

    func makeMapView() -> MKMapView {
        if let mapView { return mapView }
        let m = MKMapView()
        m.delegate = self
        m.showsUserLocation = true
        m.showsCompass = false
        m.showsScale = false
        // Only what matters while driving, so the map stays calm.
        m.pointOfInterestFilter = MKPointOfInterestFilter(including: [.gasStation, .evCharger, .parking])
        m.preferredConfiguration = Self.configuration(satellite: false)
        m.setUserTrackingMode(.follow, animated: false)
        mapView = m
        applyAppearance()
        return m
    }

    private static func configuration(satellite: Bool) -> MKMapConfiguration {
        if satellite {
            let c = MKHybridMapConfiguration(elevationStyle: .realistic)
            c.showsTraffic = true
            return c
        }
        let c = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .muted)
        c.showsTraffic = true
        return c
    }

    /// Light map by day, dark map after sunset (like CarPlay), unless chosen in Settings.
    func applyAppearance() {
        lastAppearanceCheck = Date()
        guard let m = mapView else { return }
        let dark: Bool
        switch appearance {
        case "light": dark = false
        case "dark": dark = true
        default:
            if let c = lastLocation?.coordinate {
                dark = Self.sunElevation(at: Date(), latitude: c.latitude, longitude: c.longitude) < -3
            } else {
                let hour = Calendar.current.component(.hour, from: Date())
                dark = hour < 7 || hour >= 19
            }
        }
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        if m.overrideUserInterfaceStyle != style { m.overrideUserInterfaceStyle = style }
    }

    /// The sun's height above the horizon in degrees (standard approximation, good to about a degree).
    static func sunElevation(at date: Date, latitude: Double, longitude: Double) -> Double {
        let rad = Double.pi / 180
        let days = date.timeIntervalSince1970 / 86_400 + 2_440_587.5 - 2_451_545.0
        let meanLongitude = (280.460 + 0.9856474 * days).truncatingRemainder(dividingBy: 360)
        let anomaly = (357.528 + 0.9856003 * days).truncatingRemainder(dividingBy: 360) * rad
        let eclipticLongitude = (meanLongitude + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)) * rad
        let obliquity = (23.439 - 0.0000004 * days) * rad
        let declination = asin(sin(obliquity) * sin(eclipticLongitude))
        let rightAscension = atan2(cos(obliquity) * sin(eclipticLongitude), cos(eclipticLongitude))
        let siderealTime = (280.46061837 + 360.98564736629 * days + longitude).truncatingRemainder(dividingBy: 360) * rad
        let hourAngle = siderealTime - rightAscension
        let lat = latitude * rad
        let elevation = asin(sin(lat) * sin(declination) + cos(lat) * cos(declination) * cos(hourAngle))
        return elevation / rad
    }

    func toggleSatellite() {
        satellite.toggle()
        mapView?.preferredConfiguration = Self.configuration(satellite: satellite)
    }

    func recenter() {
        following = true
        overview = false
        guard let m = mapView else { return }
        if isGuiding, let loc = lastLocation {
            updateCamera(loc, animated: true)
        } else {
            if let c = lastLocation?.coordinate ?? m.userLocation.location?.coordinate {
                m.setCamera(MKMapCamera(lookingAtCenter: c, fromDistance: Self.idleDistance, pitch: 0, heading: 0), animated: true)
            }
            m.setUserTrackingMode(.follow, animated: true)
        }
    }

    func toggleOverview() {
        guard isGuiding, let m = mapView, let r = route else { return }
        overview.toggle()
        following = !overview
        if overview {
            m.setUserTrackingMode(.none, animated: false)
            m.setVisibleMapRect(r.polyline.boundingMapRect,
                                edgePadding: UIEdgeInsets(top: 110, left: 60, bottom: 110, right: 90),
                                animated: true)
        } else if let loc = lastLocation {
            updateCamera(loc, animated: true)
        }
    }

    /// How far the camera sits from the map when you're not on a route.
    private static let idleDistance: CLLocationDistance = 650

    /// A driving view: close in and tilted, pointing where you're going,
    /// zooming out a little as you speed up (about 230 m parked, 400 m in town, 650 m on a motorway).
    private func updateCamera(_ loc: CLLocation, animated: Bool) {
        guard let m = mapView else { return }
        let heading = loc.course >= 0 ? loc.course : m.camera.heading
        let speed = max(loc.speed, 0)
        let distance = 230 + min(speed, 36) * 12
        let center = Self.move(loc.coordinate, by: distance * 0.18, bearing: heading)
        let camera = MKMapCamera(lookingAtCenter: center, fromDistance: distance, pitch: 60, heading: heading)
        m.setCamera(camera, animated: animated)
    }

    // MARK: Starting and ending a route

    func navigate(to place: SavedPlace) {
        self.place = place
        message = "Finding the best route…"
        Task { await calculateRoute(reroute: false) }
    }

    private func calculateRoute(reroute: Bool) async {
        guard let place else { return }
        let request = MKDirections.Request()
        if let here = lastLocation?.coordinate {
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: here))
        } else {
            request.source = MKMapItem.forCurrentLocation()
        }
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        request.transportType = .automobile
        do {
            let response = try await MKDirections(request: request).calculate()
            guard let best = response.routes.first else {
                message = "No driving route found."
                return
            }
            guard self.place == place else { return }   // the route was ended meanwhile
            start(best, reroute: reroute)
        } catch {
            message = reroute ? "Couldn't find a new route. Still trying…" : "No route found. Check your connection."
        }
    }

    private func start(_ newRoute: MKRoute, reroute: Bool) {
        guard let m = mapView, let place else { return }
        if let old = route { m.removeOverlay(old.polyline) }
        route = newRoute
        m.addOverlay(newRoute.polyline, level: .aboveRoads)

        points = Self.coordinates(of: newRoute.polyline)
        cum = Self.cumulative(points)
        steps = newRoute.steps.filter { !$0.instructions.isEmpty }
        stepPoint = []
        var from = 0
        for step in steps {
            let start = Self.coordinates(of: step.polyline).first ?? place.coordinate
            from = Self.nearestPoint(to: start, in: points, from: from)
            stepPoint.append(from)
        }
        stepIndex = 0
        progressIndex = 0
        spoken = []
        offRouteCount = 0
        etaSeconds = newRoute.expectedTravelTime
        etaDistance = max(cum.last ?? newRoute.distance, 1)
        lastETA = Date()

        destinationPin.coordinate = place.coordinate
        destinationPin.title = place.title
        if !m.annotations.contains(where: { $0 === destinationPin }) { m.addAnnotation(destinationPin) }

        let firstTime = !isGuiding
        isGuiding = true
        destination = place.title
        message = nil
        following = true
        overview = false
        m.setUserTrackingMode(.none, animated: false)

        if firstTime {
            locationService?.setBackgroundUpdates(true)
            speak("Starting route to \(place.title).")
            if simulate { startSimulation() }
        }
        if let loc = lastLocation {
            progress(loc)
            updateCamera(loc, animated: true)
        }
    }

    func endRoute() {
        stopSimulation()
        voice.stopSpeaking(at: .immediate)
        if let r = route { mapView?.removeOverlay(r.polyline) }
        mapView?.removeAnnotation(destinationPin)
        route = nil
        place = nil
        points = []
        cum = []
        steps = []
        stepPoint = []
        isGuiding = false
        destination = nil
        remainingTime = nil
        remainingDistance = nil
        nextInstruction = nil
        nextDistance = nil
        overview = false
        locationService?.setBackgroundUpdates(false)
        recenter()
    }

    private func arrive() {
        let name = destination ?? "your destination"
        speak("You have arrived.")
        endRoute()
        message = "You've arrived at \(name)."
        Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if self.message?.hasPrefix("You've arrived") == true { self.message = nil }
        }
    }

    // MARK: Following the route

    private func handle(_ loc: CLLocation) {
        lastLocation = loc
        if Date().timeIntervalSince(lastAppearanceCheck) > 60 { applyAppearance() }
        speed = loc.speed >= 0 ? loc.speed : nil
        onLocation?(loc)
        if !hasCentered, let m = mapView, !isGuiding {
            hasCentered = true
            m.setCamera(MKMapCamera(lookingAtCenter: loc.coordinate, fromDistance: Self.idleDistance, pitch: 0, heading: 0),
                        animated: false)
            m.setUserTrackingMode(.follow, animated: false)
        }
        guard isGuiding else { return }
        progress(loc)
        if isGuiding && following && !overview { updateCamera(loc, animated: true) }
    }

    private func progress(_ loc: CLLocation) {
        guard let place, points.count > 1 else { return }
        let here = loc.coordinate

        // Arrived?
        if loc.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude)) < 35 {
            return arrive()
        }

        // Where on the route line are we?
        let lo = max(0, progressIndex - 5)
        let hi = min(points.count - 2, progressIndex + 400)
        var best = progressIndex
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        if lo <= hi {
            for i in lo...hi {
                let d = Self.distance(from: here, toSegment: points[i], points[i + 1])
                if d < bestDistance { bestDistance = d; best = i }
            }
        }
        progressIndex = best
        let along = cum[best] + min(MKMapPoint(points[best]).distance(to: MKMapPoint(here)),
                                    cum[best + 1] - cum[best])

        // Off the route for a few updates in a row: find a new one.
        if bestDistance > 55 && loc.horizontalAccuracy < 40 {
            offRouteCount += 1
            if offRouteCount >= 3 && Date().timeIntervalSince(lastReroute) > 12 {
                lastReroute = Date()
                offRouteCount = 0
                speak("Rerouting.")
                message = "Rerouting…"
                Task { await calculateRoute(reroute: true) }
            }
        } else {
            offRouteCount = 0
        }

        // Move past maneuvers we've driven through.
        while stepIndex < steps.count && cum[stepPoint[stepIndex]] < along - 15 {
            stepIndex += 1
        }

        let total = cum.last ?? 0
        let remaining = max(0, total - along)
        remainingDistance = remaining
        remainingTime = etaSeconds * remaining / max(etaDistance, 1)

        if stepIndex < steps.count {
            let step = steps[stepIndex]
            let toTurn = max(0, cum[stepPoint[stepIndex]] - along)
            nextInstruction = step.instructions
            nextDistance = toTurn
            nextSymbol = Self.symbol(for: step.instructions)
            announce(step: stepIndex, instruction: step.instructions, distance: toTurn, speed: max(loc.speed, 0))
        } else {
            nextInstruction = "Arrive at \(place.title)"
            nextDistance = remaining
            nextSymbol = "mappin.circle.fill"
        }

        refreshETA(from: here, remaining: remaining)
    }

    /// Apple's estimate with current traffic, every two minutes.
    private func refreshETA(from here: CLLocationCoordinate2D, remaining: CLLocationDistance) {
        guard let place, Date().timeIntervalSince(lastETA) > 120 else { return }
        lastETA = Date()
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: here))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
        request.transportType = .automobile
        Task {
            if let eta = try? await MKDirections(request: request).calculateETA() {
                self.etaSeconds = eta.expectedTravelTime
                self.etaDistance = max(remaining, 1)
            }
        }
    }

    // MARK: Voice

    private func announce(step: Int, instruction: String, distance: CLLocationDistance, speed: Double) {
        let prepare = max(300, speed * 14)
        let now = max(45, speed * 4)
        if distance <= now {
            if spoken.insert("\(step)-now").inserted {
                spoken.insert("\(step)-prepare")
                speak(instruction)
            }
        } else if distance <= prepare {
            if spoken.insert("\(step)-prepare").inserted {
                speak("In \(Self.spokenDistance(distance, metric: useMetric)), \(instruction)")
            }
        }
    }

    /// Spoken alerts from elsewhere in the app (speed cameras), with the same volume ducking.
    func say(_ text: String) { speak(text) }

    private func speak(_ text: String) {
        guard voiceOn else { return }
        let session = AVAudioSession.sharedInstance()
        // Ducks Spotify while speaking, then lets it come back.
        try? session.setCategory(.playback, mode: .voicePrompt,
                                 options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        voice.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if !self.voice.isSpeaking {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    // MARK: Test drive

    private func startSimulation() {
        guard points.count > 1, let m = mapView else { return }
        simulating = true
        simDistance = 0
        m.showsUserLocation = false
        simCar.coordinate = points[0]
        m.addAnnotation(simCar)
        simTimer?.invalidate()
        simTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.simulationTick() }
        }
    }

    private func simulationTick() {
        guard simulating, points.count > 1, let total = cum.last else { return }
        let speed = 15.0   // about 54 km/h
        simDistance = min(simDistance + speed, total)
        let spot = Self.point(along: points, cum: cum, at: simDistance)
        simCar.coordinate = spot.coordinate
        let loc = CLLocation(coordinate: spot.coordinate, altitude: 0, horizontalAccuracy: 5, verticalAccuracy: 5,
                             course: spot.bearing, speed: speed, timestamp: Date())
        handle(loc)
    }

    private func stopSimulation() {
        simTimer?.invalidate()
        simTimer = nil
        if simulating {
            mapView?.removeAnnotation(simCar)
            mapView?.showsUserLocation = true
        }
        simulating = false
    }

    // MARK: MKMapViewDelegate

    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let line = overlay as? MKPolyline {
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = UIColor.systemBlue
            r.lineWidth = 9
            r.lineCap = .round
            r.lineJoin = .round
            return r
        }
        return MKOverlayRenderer(overlay: overlay)
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        if annotation === simCar {
            let v = mapView.dequeueReusableAnnotationView(withIdentifier: "car")
                ?? MKAnnotationView(annotation: annotation, reuseIdentifier: "car")
            v.annotation = annotation
            v.image = UIImage(systemName: "location.north.circle.fill",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 34, weight: .bold))?
                .withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
            return v
        }
        return nil
    }

    func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
        let touching = mapView.subviews.first?.gestureRecognizers?.contains {
            $0.state == .began || $0.state == .changed
        } ?? false
        if touching { following = false }
    }

    func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
        if mode == .none && !isGuiding { following = false }
    }

    // MARK: Geometry helpers

    private static func coordinates(of line: MKPolyline) -> [CLLocationCoordinate2D] {
        var coords = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: line.pointCount)
        line.getCoordinates(&coords, range: NSRange(location: 0, length: line.pointCount))
        return coords
    }

    private static func cumulative(_ pts: [CLLocationCoordinate2D]) -> [CLLocationDistance] {
        var out: [CLLocationDistance] = [0]
        out.reserveCapacity(pts.count)
        for i in 1..<max(pts.count, 1) {
            out.append(out[i - 1] + MKMapPoint(pts[i - 1]).distance(to: MKMapPoint(pts[i])))
        }
        return out
    }

    private static func nearestPoint(to c: CLLocationCoordinate2D, in pts: [CLLocationCoordinate2D], from: Int) -> Int {
        guard !pts.isEmpty else { return 0 }
        let target = MKMapPoint(c)
        var best = from
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        for i in min(from, pts.count - 1)..<pts.count {
            let d = MKMapPoint(pts[i]).distance(to: target)
            if d < bestDistance { bestDistance = d; best = i }
            if d < 1 { break }
        }
        return best
    }

    private static func distance(from p: CLLocationCoordinate2D,
                                 toSegment a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationDistance {
        let pp = MKMapPoint(p), pa = MKMapPoint(a), pb = MKMapPoint(b)
        let dx = pb.x - pa.x, dy = pb.y - pa.y
        let len2 = dx * dx + dy * dy
        var t = len2 > 0 ? ((pp.x - pa.x) * dx + (pp.y - pa.y) * dy) / len2 : 0
        t = max(0, min(1, t))
        return pp.distance(to: MKMapPoint(x: pa.x + t * dx, y: pa.y + t * dy))
    }

    private static func point(along pts: [CLLocationCoordinate2D], cum: [CLLocationDistance],
                              at d: CLLocationDistance) -> (coordinate: CLLocationCoordinate2D, bearing: Double) {
        var i = 0
        while i < pts.count - 2 && cum[i + 1] < d { i += 1 }
        let segment = max(cum[i + 1] - cum[i], 0.001)
        let t = min(max((d - cum[i]) / segment, 0), 1)
        let a = pts[i], b = pts[i + 1]
        let c = CLLocationCoordinate2D(latitude: a.latitude + (b.latitude - a.latitude) * t,
                                       longitude: a.longitude + (b.longitude - a.longitude) * t)
        return (c, bearing(from: a, to: b))
    }

    private static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180, lat2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let deg = atan2(y, x) * 180 / .pi
        return deg < 0 ? deg + 360 : deg
    }

    private static func move(_ c: CLLocationCoordinate2D, by meters: Double, bearing: Double) -> CLLocationCoordinate2D {
        let r = 6_371_000.0
        let b = bearing * .pi / 180
        let lat1 = c.latitude * .pi / 180, lon1 = c.longitude * .pi / 180
        let lat2 = asin(sin(lat1) * cos(meters / r) + cos(lat1) * sin(meters / r) * cos(b))
        let lon2 = lon1 + atan2(sin(b) * sin(meters / r) * cos(lat1), cos(meters / r) - sin(lat1) * sin(lat2))
        return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon2 * 180 / .pi)
    }

    // MARK: Words and icons

    static func symbol(for instruction: String) -> String {
        let s = instruction.lowercased()
        func has(_ words: String...) -> Bool { words.contains { s.contains($0) } }
        if has("arrive", "destination", "destino", "llegada") { return "mappin.circle.fill" }
        if has("u-turn", "make a u", "cambio de sentido", "media vuelta") { return "arrow.uturn.left" }
        if has("roundabout", "rotonda", "glorieta") { return "arrow.triangle.turn.up.right.circle" }
        if has("merge", "incorpór", "incorpor") { return "arrow.merge" }
        if has("exit", "salida", "take the ramp", "toma la") {
            return has("left", "izquierda") ? "arrow.up.left" : "arrow.up.right"
        }
        if has("keep left", "slight left", "mantente a la izquierda", "ligeramente a la izquierda") { return "arrow.up.left" }
        if has("keep right", "slight right", "mantente a la derecha", "ligeramente a la derecha") { return "arrow.up.right" }
        if has("left", "izquierda") { return "arrow.turn.up.left" }
        if has("right", "derecha") { return "arrow.turn.up.right" }
        return "arrow.up"
    }

    static func shownDistance(_ meters: CLLocationDistance, metric: Bool) -> String {
        if metric {
            if meters < 1000 { return "\(Int((meters / 10).rounded()) * 10) m" }
            return String(format: "%.1f km", meters / 1000)
        }
        let feet = meters * 3.28084
        if feet < 1000 { return "\(Int((feet / 50).rounded()) * 50) ft" }
        return String(format: "%.1f mi", meters / 1609.34)
    }

    static func spokenDistance(_ meters: CLLocationDistance, metric: Bool) -> String {
        if metric {
            if meters < 1000 { return "\(max(Int((meters / 50).rounded()) * 50, 50)) metres" }
            return String(format: "%.1f kilometres", meters / 1000)
        }
        let feet = meters * 3.28084
        if feet < 1000 { return "\(max(Int((feet / 100).rounded()) * 100, 100)) feet" }
        return String(format: "%.1f miles", meters / 1609.34)
    }
}
