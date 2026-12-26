import GoogleMaps
import SwiftUI

struct GoogleMapView: UIViewRepresentable {
    let controller: MapController

    func makeUIView(context: Context) -> GMSMapView { controller.makeMapView() }
    func updateUIView(_ uiView: GMSMapView, context: Context) {}
}

struct MapPanel: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @Binding var expanded: Bool
    let openSettings: () -> Void
    @State private var searching = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        ZStack {
            if maps.ready {
                GoogleMapView(controller: maps)
                overlays
            } else {
                placeholder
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
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                if !maps.isGuiding {
                    CircleButton("magnifyingglass", size: 60) { searching = true }
                        .accessibilityLabel("Search for a destination")
                }
                Spacer()
                if !maps.isGuiding {
                    CircleButton(maps.following ? "location.north.line.fill" : "location.north.line",
                                 tint: maps.following ? .blue : .primary) { maps.recenter() }
                        .accessibilityLabel("Follow my position")
                }
            }

            if let message = maps.message {
                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 8)
                    .onTapGesture { maps.message = nil }
                    .transition(.opacity)
            }

            Spacer()

            HStack(alignment: .bottom, spacing: 10) {
                SpeedBadge()
                if maps.isGuiding {
                    TripBar()
                }
                Spacer(minLength: 0)
                VStack(spacing: 10) {
                    if maps.isGuiding {
                        CircleButton(maps.overview ? "point.topleft.down.to.point.bottomright.curvepath.fill"
                                                   : "point.topleft.down.to.point.bottomright.curvepath") {
                            maps.toggleOverview()
                        }
                        .accessibilityLabel("Show the whole route")
                        CircleButton(maps.following ? "location.north.line.fill" : "location.north.line",
                                     tint: maps.following ? .blue : .primary) { maps.recenter() }
                            .accessibilityLabel("Follow my position")
                    }
                    CircleButton(maps.satellite ? "globe.europe.africa.fill" : "map") { maps.toggleSatellite() }
                        .accessibilityLabel("Map or satellite")
                    CircleButton(expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") {
                        expanded.toggle()
                    }
                    .accessibilityLabel(expanded ? "Show music and weather" : "Full-width map")
                }
            }
        }
        .padding(14)
        .animation(.easeInOut(duration: 0.2), value: maps.message)
        .animation(.easeInOut(duration: 0.2), value: maps.isGuiding)
    }

    private var placeholder: some View {
        VStack(spacing: 14) {
            Image(systemName: "map")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(maps.needsRestart(for: settings.googleKey) ? "Close and reopen Car Dash to load your new Google key."
                                                          : "Add your Google Maps key to see the map.")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            if !maps.needsRestart(for: settings.googleKey) {
                BigButton(title: "Open Settings", color: .blue, textColor: .white, action: openSettings)
                    .frame(maxWidth: 260)
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
    }
}

struct SpeedBadge: View {
    @EnvironmentObject private var location: LocationService
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let value: String = {
            guard let s = location.speed else { return "–" }
            return String(Int((s * (settings.useMetric ? 3.6 : 2.23694)).rounded()))
        }()
        VStack(spacing: -2) {
            Text(value)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(settings.useMetric ? "km/h" : "mph")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(width: 78, height: 78)
        .background(.regularMaterial, in: Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        .animation(.easeOut(duration: 0.3), value: value)
        .accessibilityElement(children: .combine)
    }
}

struct TripBar: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(timeText)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.callGreen)
                Text(detailText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Button {
                maps.endRoute()
            } label: {
                Text("End")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 76, height: 48)
                    .background(Color.red, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }

    private var timeText: String {
        guard let t = maps.remainingTime else { return maps.destination ?? "Route" }
        let minutes = Int((t / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(max(minutes, 1)) min"
    }

    private var detailText: String {
        var parts: [String] = []
        if let d = maps.remainingDistance {
            let m = Measurement(value: d, unit: UnitLength.meters)
            let shown = settings.useMetric ? m.converted(to: d < 1000 ? .meters : .kilometers)
                                           : m.converted(to: d < 1609 ? .feet : .miles)
            parts.append(shown.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                                      numberFormatStyle: .number.precision(.fractionLength(0...1)))))
        }
        if let t = maps.remainingTime {
            parts.append("arrive " + Date().addingTimeInterval(t).formatted(date: .omitted, time: .shortened))
        }
        if parts.isEmpty, let d = maps.destination { parts.append(d) }
        return parts.joined(separator: " · ")
    }
}
