import MapKit
import SwiftUI

struct AppleMapView: UIViewRepresentable {
    let controller: MapController

    func makeUIView(context: Context) -> MKMapView { controller.makeMapView() }
    func updateUIView(_ uiView: MKMapView, context: Context) {}
}

struct MapPanel: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @Binding var expanded: Bool
    @State private var searching = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        ZStack {
            AppleMapView(controller: maps)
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
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                if maps.isGuiding {
                    TurnCard()
                } else {
                    CircleButton("magnifyingglass", size: 60) { searching = true }
                        .accessibilityLabel("Search for a destination")
                }
                Spacer(minLength: 0)
                VStack(spacing: 10) {
                    if maps.isGuiding {
                        CircleButton(maps.voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                            maps.voiceOn.toggle()
                            settings.voiceGuidance = maps.voiceOn
                        }
                        .accessibilityLabel(maps.voiceOn ? "Mute directions" : "Speak directions")
                    } else {
                        CircleButton(maps.following ? "location.fill" : "location",
                                     tint: maps.following ? .blue : .primary) { maps.recenter() }
                            .accessibilityLabel("Follow my position")
                    }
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
}

/// The next turn, big and readable at a glance.
struct TurnCard: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: maps.nextSymbol)
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Color(red: 0.08, green: 0.45, blue: 0.95), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                if let d = maps.nextDistance {
                    Text(MapController.shownDistance(d, metric: settings.useMetric))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Text(maps.nextInstruction ?? "Follow the route")
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(10)
        .padding(.trailing, 8)
        .frame(maxWidth: 380, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        .accessibilityElement(children: .combine)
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
            parts.append(MapController.shownDistance(d, metric: settings.useMetric))
        }
        if let t = maps.remainingTime {
            parts.append("arrive " + Date().addingTimeInterval(t).formatted(date: .omitted, time: .shortened))
        }
        if parts.isEmpty, let d = maps.destination { parts.append(d) }
        return parts.joined(separator: " · ")
    }
}
