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
                Artwork(image: spotify.artwork, size: 84)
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
            // Swipe the song sideways to skip, without aiming for a button.
            .gesture(DragGesture(minimumDistance: 30).onEnded { g in
                guard abs(g.translation.width) > abs(g.translation.height) * 1.5 else { return }
                if g.translation.width < -50 { spotify.next() }
                if g.translation.width > 50 { spotify.previous() }
            })

            SongProgress(showTimes: false)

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
                                    .background(on ? Color.spotifyGreen : Color.raised, in: Capsule())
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

/// Full music screen: now playing with every control on the left, your Spotify home as a
/// grid of covers on the right, and search.
struct MusicScreen: View {
    @EnvironmentObject private var spotify: SpotifyController
    let openSettings: () -> Void
    let openSearch: () -> Void
    @State private var selected: String?

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 12) {
                NowPlayingPanel(openSettings: openSettings)
                    .frame(width: min(380, geo.size.width * 0.42))
                library
            }
        }
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("Your music").font(.title2.weight(.bold))
                Spacer(minLength: 8)
                Button(action: openSearch) {
                    Label("Search", systemImage: "magnifyingglass")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 46)
                        .background(Color.raised, in: Capsule())
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(.primary)
                .disabled(spotify.state != .connected)
                Button { spotify.openApp() } label: {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.headline)
                        .frame(width: 46, height: 46)
                        .background(Color.raised, in: Circle())
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(.primary)
                .accessibilityLabel("Open Spotify")
            }

            if spotify.state == .connected {
                CoverGrid(selected: $selected)
            } else {
                Text("Connect Spotify to see your playlists here.")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .glassCard()
    }
}

/// Big artwork, the song, a progress bar you can tap to jump, and all the controls.
struct NowPlayingPanel: View {
    @EnvironmentObject private var spotify: SpotifyController
    let openSettings: () -> Void

    var body: some View {
        GeometryReader { geo in
            Group {
                if spotify.state == .connected && spotify.hasTrack {
                    let art = max(110, min(geo.size.width - 40, geo.size.height - 230))
                    VStack(spacing: 12) {
                        Artwork(image: spotify.artwork, size: art)
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(spotify.title)
                                    .font(.title3.weight(.bold))
                                    .lineLimit(1)
                                Text(spotify.artist)
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            if spotify.canLike {
                                Button { spotify.toggleLike() } label: {
                                    Image(systemName: spotify.liked ? "heart.fill" : "heart")
                                        .font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(spotify.liked ? Color.spotifyGreen : Color.primary)
                                        .frame(width: 50, height: 50)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PressStyle())
                                .accessibilityLabel(spotify.liked ? "Remove from Liked Songs" : "Add to Liked Songs")
                            }
                        }
                        SongProgress()
                        HStack {
                            toggle("shuffle", on: spotify.shuffling, label: "Shuffle") { spotify.toggleShuffle() }
                            Spacer(minLength: 0)
                            ControlButton(symbol: "backward.fill", size: 26) { spotify.previous() }
                            Spacer(minLength: 0)
                            ControlButton(symbol: spotify.isPaused ? "play.fill" : "pause.fill", size: 36) { spotify.togglePlay() }
                            Spacer(minLength: 0)
                            ControlButton(symbol: "forward.fill", size: 26) { spotify.next() }
                            Spacer(minLength: 0)
                            toggle(spotify.repeatMode == 1 ? "repeat.1" : "repeat", on: spotify.repeatMode != 0,
                                   label: "Repeat") { spotify.cycleRepeat() }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SpotifyPrompt(openSettings: openSettings)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(18)
        .glassCard()
    }

    private func toggle(_ symbol: String, on: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(on ? Color.spotifyGreen : Color.secondary)
                .frame(width: 46, height: 46)
                .overlay(alignment: .bottom) {
                    Circle().fill(on ? Color.spotifyGreen : Color.clear).frame(width: 5, height: 5)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .accessibilityValue(on ? "On" : "Off")
    }
}

/// Elapsed and remaining time with a bar; tap or drag along it to jump.
struct SongProgress: View {
    @EnvironmentObject private var spotify: SpotifyController
    var showTimes = true
    @State private var dragging: Double?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let duration = max(1, spotify.durationMs)
            let now = spotify.position(at: context.date)
            let fraction = dragging ?? Double(now) / Double(duration)
            VStack(spacing: 4) {
                GeometryReader { bar in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.raised)
                        Capsule().fill(Color.primary)
                            .frame(width: max(6, bar.size.width * fraction))
                    }
                    .frame(height: dragging == nil ? 6 : 10)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { g in dragging = min(1, max(0, g.location.x / max(1, bar.size.width))) }
                        .onEnded { _ in
                            if let f = dragging { spotify.seek(toFraction: f) }
                            dragging = nil
                        })
                }
                .frame(height: showTimes ? 24 : 16)
                if showTimes {
                HStack {
                    Text(Self.time(Int(fraction * Double(duration))))
                    Spacer()
                    Text("-" + Self.time(duration - Int(fraction * Double(duration))))
                }
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                }
            }
        }
        .animation(.easeOut(duration: 0.15), value: dragging == nil)
    }

    static func time(_ ms: Int) -> String {
        let s = max(0, ms) / 1000
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Your Spotify home rows as tabs, with the chosen row as a big grid of covers.
struct CoverGrid: View {
    @EnvironmentObject private var spotify: SpotifyController
    @Binding var selected: String?

    private var current: SpotifySection? {
        spotify.sections.first { $0.id == selected } ?? spotify.sections.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                            Button { selected = section.id } label: {
                                Text(section.title)
                                    .font(.headline)
                                    .lineLimit(1)
                                    .padding(.horizontal, 16)
                                    .frame(height: 42)
                                    .foregroundStyle(on ? Color.black : Color.primary)
                                    .background(on ? Color.spotifyGreen : Color.raised, in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                if let section = current {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120, maximum: 170), spacing: 14, alignment: .top)],
                                  spacing: 16) {
                            ForEach(section.items) { item in
                                Button { spotify.play(item.id) } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Color.clear
                                            .aspectRatio(1, contentMode: .fit)
                                            .overlay {
                                                GeometryReader { g in Artwork(image: item.image, size: g.size.width) }
                                            }
                                        Text(item.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        if !item.subtitle.isEmpty {
                                            Text(item.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .buttonStyle(PressStyle())
                                .foregroundStyle(.primary)
                                .accessibilityLabel("Play \(item.title)")
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    .id(section.id)   // start each tab at the top
                }
            }
        }
    }
}

/// Search Spotify for songs, artists, albums and playlists, and play one with a tap.
struct MusicSearchView: View {
    @EnvironmentObject private var spotify: SpotifyController
    let close: () -> Void
    @StateObject private var search = MusicSearch()
    @State private var text = ""

    var body: some View {
        SearchOverlay(placeholder: "Songs, artists or playlists", symbol: "music.magnifyingglass", text: $text,
                      busy: search.searching, onCancel: close,
                      onSubmit: { if let first = search.songs.first { play(first) } }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let error = search.error {
                        Text(error).font(.headline).foregroundStyle(.secondary)
                    } else if search.songs.isEmpty && search.others.isEmpty {
                        Text("Type a song, artist, album or playlist.")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    if !search.songs.isEmpty {
                        Text("Songs").font(.title3.weight(.bold))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            ForEach(search.songs) { song in
                                ResultRow(title: song.title, subtitle: song.subtitle, trailing: "play.circle.fill",
                                          action: { play(song) }) {
                                    RemoteCover(url: song.imageURL, size: 46, round: false)
                                }
                            }
                        }
                    }
                    if !search.others.isEmpty {
                        Text("Artists, albums and playlists").font(.title3.weight(.bold))
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 14) {
                                ForEach(search.others) { item in
                                    Button { play(item) } label: {
                                        VStack(alignment: .leading, spacing: 5) {
                                            RemoteCover(url: item.imageURL, size: 124, round: item.kind == .artist)
                                            Text(item.title)
                                                .font(.subheadline.weight(.semibold))
                                                .lineLimit(1)
                                            Text(item.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 124, alignment: .leading)
                                    }
                                    .buttonStyle(PressStyle())
                                    .foregroundStyle(.primary)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            let controller = spotify
            search.onExpired = { [weak controller] in controller?.authorize() }
        }
        .onChange(of: text) { _, newValue in
            search.search(newValue, token: spotify.accessToken)
        }
    }

    private func play(_ item: MusicResult) {
        spotify.play(item.id)
        close()
    }
}

/// A cover picture from Spotify's servers, with a placeholder while it loads.
struct RemoteCover: View {
    let url: URL?
    let size: CGFloat
    let round: Bool

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    Color.raised
                    Image(systemName: "music.note").foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: round ? size / 2 : size * 0.12, style: .continuous))
    }
}
