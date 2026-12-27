import MapKit
import SwiftUI

struct AppleMapView: UIViewRepresentable {
    let controller: MapController

    func makeUIView(context: Context) -> MKMapView { controller.makeMapView() }
    func updateUIView(_ uiView: MKMapView, context: Context) {}
}

/// The map card. While driving it shows only what you need: the next turn, your speed with the
/// limit, a camera warning when one is ahead, and the trip bar. Tap the map for the other buttons.
struct MapPanel: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @EnvironmentObject private var road: RoadInfo
    @Binding var expanded: Bool
    @State private var searching = false
    @State private var showTools = false
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        ZStack {
            AppleMapView(controller: maps)
                .simultaneousGesture(TapGesture().onEnded { revealTools() })
            overlays
            if location.denied {
                Text("Location is off for Car Dash. Turn it on in Settings › Privacy & Security › Location Services.")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .padding(40)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.35), lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        .sheet(isPresented: $searching) {
            SearchSheet()
                .environmentObject(maps)
                .environmentObject(settings)
                .environmentObject(location)
        }
    }

    private var overlays: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                if maps.isGuiding {
                    TurnCard()
                } else {
                    CircleButton("magnifyingglass", size: 56) { searching = true }
                        .accessibilityLabel("Search for a destination")
                }
                Spacer(minLength: 0)
                if showTools {
                    tools.transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            if let d = road.cameraDistance {
                CameraBanner(distance: d, limit: road.cameraLimit)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }

            if let message = maps.message {
                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .onTapGesture { maps.message = nil }
                    .transition(.opacity)
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom, spacing: 8) {
                SpeedCluster()
                if maps.isGuiding {
                    TripBar()
                }
                Spacer(minLength: 0)
                if !maps.following {
                    CircleButton("location.north.line.fill", size: 52, tint: .blue) { maps.recenter() }
                        .accessibilityLabel("Back to my position")
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .padding(12)
        .animation(.easeInOut(duration: 0.2), value: maps.message)
        .animation(.easeInOut(duration: 0.2), value: maps.isGuiding)
        .animation(.easeInOut(duration: 0.2), value: maps.following)
        .animation(.easeInOut(duration: 0.2), value: showTools)
        .animation(.easeInOut(duration: 0.25), value: road.cameraDistance == nil)
    }

    /// The extra buttons, shown for a few seconds after you tap the map.
    private var tools: some View {
        VStack(spacing: 8) {
            if maps.isGuiding {
                CircleButton(maps.voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill", size: 50) {
                    maps.voiceOn.toggle()
                    settings.voiceGuidance = maps.voiceOn
                    revealTools()
                }
                .accessibilityLabel(maps.voiceOn ? "Mute directions" : "Speak directions")
                CircleButton(maps.overview ? "point.topleft.down.to.point.bottomright.curvepath.fill"
                                           : "point.topleft.down.to.point.bottomright.curvepath", size: 50) {
                    maps.toggleOverview()
                    revealTools()
                }
                .accessibilityLabel("Show the whole route")
            }
            CircleButton(maps.satellite ? "globe.europe.africa.fill" : "map", size: 50) {
                maps.toggleSatellite()
                revealTools()
            }
            .accessibilityLabel("Map or satellite")
            CircleButton(expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", size: 50) {
                expanded.toggle()
                revealTools()
            }
            .accessibilityLabel(expanded ? "Show Spotify" : "Full-width map")
        }
    }

    private func revealTools() {
        showTools = true
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if !Task.isCancelled { showTools = false }
        }
    }
}

/// The next turn: icon, distance and street, compact.
struct TurnCard: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: maps.nextSymbol)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 50, height: 50)
                .background(Color(red: 0.08, green: 0.45, blue: 0.95), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                if let d = maps.nextDistance {
                    Text(MapController.shownDistance(d, metric: settings.useMetric))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Text(maps.nextInstruction ?? "Follow the route")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
        .padding(8)
        .padding(.trailing, 6)
        .frame(maxWidth: 320, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 5, y: 2)
        .accessibilityElement(children: .combine)
    }
}

/// Your speed, with the road's limit sign beside it. The speed turns red when you're over.
struct SpeedCluster: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var road: RoadInfo

    var body: some View {
        let factor = settings.useMetric ? 3.6 : 2.23694
        let shown: Int? = maps.speed.map { Int(($0 * factor).rounded()) }
        let kmh: Double? = maps.speed.map { $0 * 3.6 }
        let over = settings.showSpeedLimit && road.speedLimit != nil && kmh != nil && kmh! > road.speedLimit!.kmh + 2

        HStack(spacing: -8) {
            VStack(spacing: -3) {
                Text(shown.map { String($0) } ?? "–")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(over ? Color.white : Color.primary)
                    .contentTransition(.numericText())
                Text(settings.useMetric ? "km/h" : "mph")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(over ? Color.white.opacity(0.85) : Color.secondary)
            }
            .frame(width: 66, height: 66)
            .background(over ? AnyShapeStyle(Color.red) : AnyShapeStyle(Material.regularMaterial), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
            .shadow(color: .black.opacity(0.18), radius: 5, y: 2)

            if settings.showSpeedLimit, let limit = road.speedLimit {
                LimitSign(limit: limit, size: 48)
                    .offset(y: -14)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: road.speedLimit)
        .animation(.easeOut(duration: 0.25), value: over)
        .accessibilityElement(children: .combine)
    }
}

/// A round speed-limit sign, white with a red ring, showing the number on the real road sign
/// (mph in the UK, with a small "mph" so it's never confused with km/h).
struct LimitSign: View {
    let limit: SpeedLimit
    var size: CGFloat = 48

    var body: some View {
        VStack(spacing: -size * 0.04) {
            Text("\(limit.value)")
                .font(.system(size: size * (limit.mph ? 0.36 : 0.42), weight: .heavy, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
            if limit.mph {
                Text("mph")
                    .font(.system(size: size * 0.17, weight: .bold, design: .rounded))
            }
        }
        .foregroundStyle(Color.black)
        .frame(width: size, height: size)
        .background(Circle().fill(Color.white))
        .overlay(Circle().strokeBorder(Color.red, lineWidth: size * 0.12))
        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Speed limit \(limit.value) \(limit.mph ? "miles" : "kilometres") per hour")
    }
}

struct CameraBanner: View {
    @EnvironmentObject private var settings: AppSettings
    let distance: CLLocationDistance
    let limit: SpeedLimit?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "camera.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.orange, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text("Speed camera")
                    .font(.subheadline.weight(.bold))
                Text(MapController.shownDistance(distance, metric: settings.useMetric))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if let limit {
                LimitSign(limit: limit, size: 34)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.orange, lineWidth: 2))
        .shadow(color: .black.opacity(0.15), radius: 5, y: 2)
        .accessibilityElement(children: .combine)
    }
}

/// Time left, distance, arrival time and End, compact.
struct TripBar: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(timeText)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.callGreen)
                Text(detailText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Button {
                maps.endRoute()
            } label: {
                Text("End")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 40)
                    .background(Color.red, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 5, y: 2)
    }

    private var timeText: String {
        guard let t = maps.remainingTime else { return maps.destination ?? "Route" }
        let minutes = Int((t / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(max(minutes, 1)) min"
    }

    private var detailText: String {
        var parts: [String] = []
        if let d = maps.remainingDistance {
            parts.append(MapController.shownDistance(d, metric: settings.useMetric))
        }
        if let t = maps.remainingTime {
            parts.append(Date().addingTimeInterval(t).formatted(date: .omitted, time: .shortened))
        }
        return parts.joined(separator: " · ")
    }
}
