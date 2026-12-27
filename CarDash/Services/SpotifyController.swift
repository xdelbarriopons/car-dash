import SpotifyiOS
import SwiftUI
import UIKit

struct SpotifyShortcut: Identifiable {
    let id: String          // Spotify URI
    let title: String
    let subtitle: String
    var image: UIImage?
}

/// One row of Spotify's home, such as "Recently played" or your playlists.
struct SpotifySection: Identifiable {
    let id: String
    let order: Int
    let title: String
    var items: [SpotifyShortcut]
}

/// Talks to the Spotify app on the phone through Spotify's App Remote SDK:
/// now playing, artwork, play/pause/skip and your recent playlists.
@MainActor
final class SpotifyController: NSObject, ObservableObject, SPTAppRemoteDelegate, SPTAppRemotePlayerStateDelegate {
    enum State { case notConfigured, disconnected, connecting, connected }

    @Published var state: State = .notConfigured
    @Published var title = ""
    @Published var artist = ""
    @Published var album = ""
    @Published var isPaused = true
    @Published var artwork: UIImage?
    @Published var sections: [SpotifySection] = []
    @Published var loadingSections = false

    /// Every playlist or album from every section, without repeats.
    var shortcuts: [SpotifyShortcut] {
        var seen = Set<String>()
        return sections.flatMap(\.items).filter { seen.insert($0.id).inserted }
    }
    @Published var lastError: String?

    static let redirectURL = URL(string: "cardash://spotify-login")!

    private var appRemote: SPTAppRemote?
    private var currentTrackURI = ""

    private var token: String? {
        get { Keychain.get("spotifyToken") }
        set { Keychain.set("spotifyToken", newValue) }
    }

    var hasTrack: Bool { !title.isEmpty }

    func configure(clientID: String) {
        appRemote?.disconnect()
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else {
            appRemote = nil
            state = .notConfigured
            return
        }
        let configuration = SPTConfiguration(clientID: id, redirectURL: Self.redirectURL)
        let remote = SPTAppRemote(configuration: configuration, logLevel: .error)
        remote.delegate = self
        remote.connectionParameters.accessToken = token
        appRemote = remote
        state = .disconnected
    }

    /// Opens Spotify briefly to approve Car Dash, then comes back and connects.
    func authorize(playing uri: String = "") {
        guard let remote = appRemote else { return }
        state = .connecting
        lastError = nil
        remote.authorizeAndPlayURI(uri) { installed in
            Task { @MainActor in
                if !installed {
                    self.state = .disconnected
                    self.lastError = "The Spotify app isn't installed."
                }
            }
        }
    }

    /// Handles cardash://spotify-login?... coming back from the Spotify app.
    func handle(url: URL) -> Bool {
        guard url.scheme == Self.redirectURL.scheme, let remote = appRemote else { return false }
        let params = remote.authorizationParameters(from: url)
        if let accessToken = params?[SPTAppRemoteAccessTokenKey] {
            token = accessToken
            remote.connectionParameters.accessToken = accessToken
            state = .disconnected
            connect()
        } else if let message = params?[SPTAppRemoteErrorDescriptionKey] {
            lastError = message
            state = .disconnected
        }
        return true
    }

    func connect() {
        guard let remote = appRemote, !remote.isConnected,
              remote.connectionParameters.accessToken != nil,
              state != .connecting else { return }
        state = .connecting
        remote.connect()
    }

    func disconnect() {
        if appRemote?.isConnected == true { appRemote?.disconnect() }
    }

    // MARK: Controls

    func togglePlay() {
        guard let api = appRemote?.playerAPI, state == .connected else { return authorize() }
        if isPaused { api.resume(nil) } else { api.pause(nil) }
        isPaused.toggle()
    }

    func next() {
        guard state == .connected else { return authorize() }
        appRemote?.playerAPI?.skip(toNext: nil)
    }

    func previous() {
        guard state == .connected else { return authorize() }
        appRemote?.playerAPI?.skip(toPrevious: nil)
    }

    func play(_ uri: String) {
        guard state == .connected, let api = appRemote?.playerAPI else { return authorize(playing: uri) }
        api.play(uri, callback: nil)
    }

    func openApp() {
        if let url = URL(string: "spotify:") { UIApplication.shared.open(url) }
    }

    // MARK: SPTAppRemoteDelegate

    nonisolated func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        Task { @MainActor in self.didConnect() }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        Task { @MainActor in
            self.state = .disconnected
            // An expired token is the usual cause; the card then offers "Connect Spotify".
        }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        Task { @MainActor in self.state = .disconnected }
    }

    // MARK: SPTAppRemotePlayerStateDelegate

    nonisolated func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        let track = playerState.track
        let paused = playerState.isPaused
        Task { @MainActor in self.apply(track: track, paused: paused) }
    }

    // MARK: Private

    private func didConnect() {
        state = .connected
        lastError = nil
        guard let remote = appRemote else { return }
        remote.playerAPI?.delegate = self
        remote.playerAPI?.subscribe(toPlayerState: { _, _ in })
        remote.playerAPI?.getPlayerState { result, _ in
            guard let s = result as? SPTAppRemotePlayerState else { return }
            let track = s.track
            let paused = s.isPaused
            Task { @MainActor in self.apply(track: track, paused: paused) }
        }
        loadShortcuts()
    }

    private func apply(track: SPTAppRemoteTrack, paused: Bool) {
        isPaused = paused
        title = track.name
        artist = track.artist.name
        album = track.album.name
        guard track.uri != currentTrackURI else { return }
        currentTrackURI = track.uri
        appRemote?.imageAPI?.fetchImage(forItem: track, with: CGSize(width: 400, height: 400)) { result, _ in
            let image = result as? UIImage
            Task { @MainActor in
                withAnimation(.easeInOut(duration: 0.25)) { self.artwork = image }
            }
        }
    }

    /// Loads the rows of Spotify's home screen (recently played, your playlists, made for you…).
    func loadShortcuts() {
        guard state == .connected, let content = appRemote?.contentAPI else { return }
        loadingSections = true
        content.fetchRecommendedContentItems(forType: SPTAppRemoteContentTypeDefault,
                                             flattenContainers: false) { result, _ in
            let top = result as? [SPTAppRemoteContentItem] ?? []
            Task { @MainActor in self.loadSections(from: top) }
        }
    }

    private func loadSections(from top: [SPTAppRemoteContentItem]) {
        sections = []
        let containers = top.filter { $0.isContainer }
        if containers.isEmpty {
            // Spotify sent playable items directly: show them as one row.
            addSection(id: "for-you", order: 0, title: "For you", items: top.filter { $0.isPlayable })
            loadingSections = false
            return
        }
        for (order, container) in containers.prefix(6).enumerated() {
            let id = container.identifier
            let title = container.title ?? "For you"
            appRemote?.contentAPI?.fetchChildren(of: container) { result, _ in
                let children = (result as? [SPTAppRemoteContentItem] ?? []).filter { $0.isPlayable }
                Task { @MainActor in
                    self.addSection(id: id, order: order, title: title, items: Array(children.prefix(16)))
                    self.loadingSections = false
                }
            }
        }
    }

    private func addSection(id: String, order: Int, title: String, items: [SPTAppRemoteContentItem]) {
        guard !items.isEmpty else { return }
        let shortcuts = items.map {
            SpotifyShortcut(id: $0.uri, title: $0.title ?? "", subtitle: $0.subtitle ?? "", image: nil)
        }
        sections.removeAll { $0.id == id }
        sections.append(SpotifySection(id: id, order: order, title: title, items: shortcuts))
        sections.sort { $0.order < $1.order }
        for item in items {
            let uri = item.uri
            appRemote?.imageAPI?.fetchImage(forItem: item, with: CGSize(width: 240, height: 240)) { result, _ in
                guard let image = result as? UIImage else { return }
                Task { @MainActor in self.setImage(image, for: uri) }
            }
        }
    }

    private func setImage(_ image: UIImage, for uri: String) {
        for s in sections.indices {
            for i in sections[s].items.indices where sections[s].items[i].id == uri {
                sections[s].items[i].image = image
            }
        }
    }
}
