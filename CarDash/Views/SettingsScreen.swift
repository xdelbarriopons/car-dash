import SwiftUI
import UIKit

struct SettingsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var spotify: SpotifyController
    @EnvironmentObject private var road: RoadInfo

    @State private var clientID = ""
    @State private var copied: String?

    private var bundleID: String { Bundle.main.bundleIdentifier ?? "unknown" }

    var body: some View {
        Form {
            Section {
                TextField("Spotify Client ID", text: $clientID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save Client ID") {
                    settings.spotifyClientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
                    spotify.configure(clientID: settings.spotifyClientID)
                }
                .disabled(clientID.trimmingCharacters(in: .whitespaces).isEmpty)
                Toggle("Start Spotify automatically", isOn: $settings.autoStartSpotify)
                    .onChange(of: settings.autoStartSpotify) { _, on in spotify.autoStart = on }
                copyRow("Redirect URI", SpotifyController.redirectURL.absoluteString)
                copyRow("Bundle ID", bundleID)
                HStack {
                    Text("Status")
                    Spacer()
                    Text(statusText).foregroundStyle(.secondary)
                }
                if spotify.state != .notConfigured {
                    Button(spotify.state == .connected ? "Reconnect Spotify" : "Connect Spotify") {
                        spotify.authorize()
                    }
                }
            } header: {
                Text("Spotify")
            } footer: {
                Text("When Spotify is asleep or its login has run out, Car Dash opens it for a second and comes back. Paste the Redirect URI and Bundle ID into your app on developer.spotify.com, and tick both iOS and Web API there (Web API is used for search).")
            }

            Section {
                WallpaperPicker()
            } header: {
                Text("Background")
            } footer: {
                Text("Song artwork uses the cover of whatever is playing, blurred.")
            }

            Section {
                Toggle("Kilometres", isOn: $settings.useMetric)
                    .onChange(of: settings.useMetric) { _, on in maps.useMetric = on }
                Picker("Map colours", selection: $settings.mapAppearance) {
                    Text("Automatic").tag("auto")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .onChange(of: settings.mapAppearance) { _, value in maps.appearance = value }
                Toggle("Spoken directions", isOn: $settings.voiceGuidance)
                    .onChange(of: settings.voiceGuidance) { _, on in maps.voiceOn = on }
                Toggle("Show speed limits", isOn: $settings.showSpeedLimit)
                Toggle("Speed camera alerts", isOn: $settings.cameraAlerts)
                    .onChange(of: settings.cameraAlerts) { _, on in road.camerasEnabled = on }
                Toggle("Simulate driving along routes", isOn: $settings.simulateDriving)
                    .onChange(of: settings.simulateDriving) { _, on in maps.simulate = on }
            } header: {
                Text("Driving")
            } footer: {
                Text(road.hasData
                     ? "Speed limits and fixed speed cameras come from OpenStreetMap (Andorra, Catalonia, France and the UK), may be incomplete, and are refreshed weekly with each build. French camera positions are left out, because France only allows apps to warn of wider danger zones. Always follow the road signs. Automatic map colours switch to dark after sunset. Simulation moves you along a route without driving, so you can test at home."
                     : "This build has no speed limit data. Simulation moves you along a route without driving, so you can test at home.")
            }

            Section("Phone") {
                Button("Clear recent calls", role: .destructive) { settings.recents.removeAll() }
                Button("Clear recent destinations", role: .destructive) { settings.recentPlaces.removeAll() }
            }

            Section("About") {
                Text("Car Dash \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                Text("Maps, search and directions by Apple Maps. Speed limits and cameras © OpenStreetMap contributors (ODbL).")
                    .foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .glassCard(thick: true)
        .overlay(alignment: .top) {
            if let copied {
                Text("Copied \(copied)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 10)
                    .transition(.opacity)
            }
        }
        .onAppear {
            clientID = settings.spotifyClientID
        }
    }

    private var statusText: String {
        switch spotify.state {
        case .notConfigured: return "Not set up"
        case .disconnected: return "Not connected"
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        }
    }

    private func copyRow(_ label: String, _ value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            withAnimation { copied = label }
            Task {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                withAnimation { if copied == label { copied = nil } }
            }
        } label: {
            HStack {
                Text(label).foregroundStyle(.primary)
                Spacer()
                Text(value)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "doc.on.doc").foregroundStyle(.blue)
            }
        }
    }
}
