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

/// The music card on the right of the dashboard.
struct MusicCard: View {
    @EnvironmentObject private var spotify: SpotifyController
    let open: () -> Void
    let openSettings: () -> Void

    var body: some View {
        Group {
            if spotify.state == .connected && spotify.hasTrack {
                nowPlaying
            } else {
                SpotifyPrompt(openSettings: openSettings)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard()
    }

    private var nowPlaying: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Artwork(image: spotify.artwork, size: 78)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spotify.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text(spotify.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: open)

            Spacer(minLength: 0)

            HStack {
                ControlButton(symbol: "backward.fill", size: 24) { spotify.previous() }
                Spacer(minLength: 0)
                ControlButton(symbol: spotify.isPaused ? "play.fill" : "pause.fill", size: 32) { spotify.togglePlay() }
                Spacer(minLength: 0)
                ControlButton(symbol: "forward.fill", size: 24) { spotify.next() }
            }
        }
    }
}

/// Full music screen: big now playing on the left, your recent Spotify picks on the right.
struct MusicScreen: View {
    @EnvironmentObject private var spotify: SpotifyController
    let openSettings: () -> Void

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
                    Text("Jump back in").font(.title2.weight(.bold))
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
                if spotify.shortcuts.isEmpty {
                    Text(spotify.state == .connected ? "Loading your music…" : "Connect Spotify to see your playlists here.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 12)], spacing: 14) {
                            ForEach(spotify.shortcuts) { item in
                                Button {
                                    spotify.play(item.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Artwork(image: item.image, size: 112)
                                        Text(item.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                            .frame(width: 112, alignment: .leading)
                                    }
                                }
                                .buttonStyle(PressStyle())
                                .foregroundStyle(.primary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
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
