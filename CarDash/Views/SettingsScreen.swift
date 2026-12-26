import SwiftUI
import UIKit

struct SettingsScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var spotify: SpotifyController
    @EnvironmentObject private var weather: WeatherService

    @State private var googleKey = ""
    @State private var clientID = ""
    @State private var copied: String?

    private var bundleID: String { Bundle.main.bundleIdentifier ?? "unknown" }

    var body: some View {
        Form {
            Section {
                SecureField("Google Maps API key", text: $googleKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save key") {
                    settings.googleKey = googleKey.trimmingCharacters(in: .whitespacesAndNewlines)
                    maps.setup(apiKey: settings.googleKey)
                }
                .disabled(googleKey.trimmingCharacters(in: .whitespaces).isEmpty)
                if maps.needsRestart(for: settings.googleKey) {
                    Text("Close Car Dash from the app switcher and open it again to use the new key.")
                        .foregroundStyle(.orange)
                } else if maps.ready {
                    Label("Google Maps is set up", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
            } header: {
                Text("Google Maps")
            } footer: {
                Text("Needs Maps SDK for iOS, Navigation SDK and Places API (New) enabled on the key. The key is stored in this iPhone's Keychain only.")
            }

            Section {
                TextField("Spotify Client ID", text: $clientID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save Client ID") {
                    settings.spotifyClientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
                    spotify.configure(clientID: settings.spotifyClientID)
                }
                .disabled(clientID.trimmingCharacters(in: .whitespaces).isEmpty)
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
                Text("Paste the Redirect URI and Bundle ID into your app on developer.spotify.com.")
            }

            Section {
                Toggle("Kilometres and °C", isOn: $settings.useMetric)
                    .onChange(of: settings.useMetric) { _, _ in weather.refreshSoon() }
                Toggle("Simulate driving along routes", isOn: $settings.simulateDriving)
                    .onChange(of: settings.simulateDriving) { _, on in maps.simulate = on }
            } header: {
                Text("Driving")
            } footer: {
                Text("Simulation moves you along the route without driving, so you can test navigation at home.")
            }

            Section("Phone") {
                Button("Clear recent calls", role: .destructive) { settings.recents.removeAll() }
                Button("Clear recent destinations", role: .destructive) { settings.recentPlaces.removeAll() }
            }

            Section("About") {
                Text("Car Dash \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))")
                Text("Weather data by Open-Meteo.com (CC BY 4.0). Maps and directions by Google.")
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
            googleKey = settings.googleKey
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
