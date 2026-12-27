import SwiftUI
import UIKit

struct Artwork: View {
    let image: UIImage?
    var size: CGFloat

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(white: 0.25), Color(white: 0.12)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(Color.spotifyGreen)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.12, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
    }
}

struct ControlButton: View {
    let symbol: String
    var size: CGFloat = 28
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: size * 2.1, height: size * 2.1)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

/// Shown when Spotify isn't connected yet.
struct SpotifyPrompt: View {
    @EnvironmentObject private var spotify: SpotifyController
    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text(headline)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
            switch spotify.state {
            case .notConfigured:
                BigButton(title: "Set up Spotify", action: openSettings)
            case .connecting:
                ProgressView().controlSize(.large)
            case .connected:
                BigButton(title: "Play", action: { spotify.togglePlay() })
            case .disconnected:
                BigButton(title: "Connect Spotify", action: { spotify.authorize() })
            }
            if let error = spotify.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var headline: String {
        switch spotify.state {
        case .notConfigured: return "Connect your music service"
        case .connecting: return "Connecting to Spotify…"
        case .connected: return "Nothing playing"
        case .disconnected: return "Connect your music service"
        }
    }
}

/// The big Spotify card on the dashboard: now playing, large controls,
/// and your Spotify rows (recently played, your playlists…) one tap away.
struct MusicCard: View {
    @EnvironmentObject private var spotify: SpotifyController
    let open: () -> Void
    let openSettings: () -> Void
    @State private var selected: String?

    var body: some View {
        Group {
            if spotify.state == .connected {
                VStack(spacing: 10) {
                    if spotify.hasTrack {
                        nowPlaying
                    } else {
                        Text("Pick something to play")
                            .font(.title3.weight(.bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    PlaylistPicker(selected: $selected, tile: 86)
                }
            } else {
                SpotifyPrompt(openSettings: openSettings)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard()
    }

    private var nowPlaying: some View {
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                Artwork(image: spotify.artwork, size: 92)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spotify.title)
                        .font(.title3.weight(.bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    Text(spotify.artist)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: open)

            HStack {
                ControlButton(symbol: "backward.fill", size: 28) { spotify.previous() }
                Spacer(minLength: 0)
                ControlButton(symbol: spotify.isPaused ? "play.fill" : "pause.fill", size: 38) { spotify.togglePlay() }
                Spacer(minLength: 0)
                ControlButton(symbol: "forward.fill", size: 28) { spotify.next() }
            }
            .padding(.horizontal, 6)
        }
    }
}

/// Tabs for each Spotify row, then a sideways strip of covers. Tap a cover to play it.
struct PlaylistPicker: View {
    @EnvironmentObject private var spotify: SpotifyController
    @Binding var selected: String?
    var tile: CGFloat

    private var current: SpotifySection? {
        spotify.sections.first { $0.id == selected } ?? spotify.sections.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if spotify.sections.isEmpty {
                HStack(spacing: 10) {
                    if spotify.loadingSections { ProgressView() }
                    Text(spotify.loadingSections ? "Loading your playlists…" : "Your playlists will show here.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reload") { spotify.loadShortcuts() }
                        .font(.headline)
                        .frame(minHeight: 44)
                }
                .frame(maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(spotify.sections) { section in
                            let on = section.id == current?.id
                            Button {
                                selected = section.id
                            } label: {
                                Text(section.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .padding(.horizontal, 14)
                                    .frame(height: 36)
                                    .foregroundStyle(on ? Color.black : Color.primary)
                                    .background(on ? Color.spotifyGreen : Color.white.opacity(0.35), in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }

                if let section = current {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(section.items) { item in
                                Button {
                                    spotify.play(item.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Artwork(image: item.image, size: tile)
                                        Text(item.title)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .frame(width: tile, alignment: .leading)
                                    }
                                }
                                .buttonStyle(PressStyle())
                                .foregroundStyle(.primary)
                                .accessibilityLabel("Play \(item.title)")
                            }
                        }
                    }
                    .id(section.id)   // start each tab at its first cover
                }
            }
        }
    }
}

/// Full music screen: big now playing on the left, your recent Spotify picks on the right.
struct MusicScreen: View {
    @EnvironmentObject private var spotify: SpotifyController
    let openSettings: () -> Void
    @State private var selected: String?

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 10) {
                if spotify.state == .connected && spotify.hasTrack {
                    Artwork(image: spotify.artwork, size: 170)
                    VStack(spacing: 2) {
                        Text(spotify.title).font(.title3.weight(.bold)).lineLimit(1)
                        Text(spotify.artist).font(.headline).foregroundStyle(.secondary).lineLimit(1)
                    }
                    HStack(spacing: 18) {
                        ControlButton(symbol: "backward.fill", size: 28) { spotify.previous() }
                        ControlButton(symbol: spotify.isPaused ? "play.fill" : "pause.fill", size: 38) { spotify.togglePlay() }
                        ControlButton(symbol: "forward.fill", size: 28) { spotify.next() }
                    }
                } else {
                    SpotifyPrompt(openSettings: openSettings)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassCard()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Your music").font(.title2.weight(.bold))
                    Spacer()
                    Button {
                        spotify.openApp()
                    } label: {
                        Label("Open Spotify", systemImage: "arrow.up.forward.app")
                            .font(.headline)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.regularMaterial, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
                if spotify.state == .connected {
                    PlaylistPicker(selected: $selected, tile: 120)
                    Spacer(minLength: 0)
                } else {
                    Text("Connect Spotify to see your playlists here.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minWidth: 0)
            .layoutPriority(1)
            .glassCard()
        }
    }
}
