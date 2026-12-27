import Foundation

/// One search result from Spotify: a song, artist, album or playlist.
struct MusicResult: Identifiable, Hashable {
    enum Kind: String { case track, artist, album, playlist }
    let id: String          // Spotify URI, which is also what we play
    let kind: Kind
    let title: String
    let subtitle: String
    let imageURL: URL?
}

/// Searches Spotify's catalogue with the Web API, using the login Car Dash already has.
@MainActor
final class MusicSearch: ObservableObject {
    @Published private(set) var songs: [MusicResult] = []
    @Published private(set) var others: [MusicResult] = []    // artists, albums and playlists
    @Published private(set) var searching = false
    @Published var error: String?

    /// Called when Spotify says the login has run out, so it can be renewed.
    var onExpired: (() -> Void)?

    private var task: Task<Void, Never>?

    func search(_ text: String, token: String?) {
        task?.cancel()
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            songs = []
            others = []
            searching = false
            error = nil
            return
        }
        guard let token else {
            error = "Connect Spotify first."
            return
        }
        searching = true
        task = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)   // wait until you stop typing
            guard !Task.isCancelled else { return }
            await run(query, token: token)
        }
    }

    private func run(_ query: String, token: String) async {
        var parts = URLComponents(string: "https://api.spotify.com/v1/search")!
        parts.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "type", value: "track,artist,album,playlist"),
            URLQueryItem(name: "limit", value: "8")
        ]
        var request = URLRequest(url: parts.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 12

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard !Task.isCancelled else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200:
                let page = try JSONDecoder().decode(Page.self, from: data)
                songs = page.tracks?.items.compactMap { $0 }.map { t in
                    MusicResult(id: t.uri, kind: .track, title: t.name,
                                subtitle: (t.artists ?? []).map(\.name).joined(separator: ", "),
                                imageURL: Self.smallest(t.album?.images))
                } ?? []
                var more: [MusicResult] = []
                more += page.artists?.items.compactMap { $0 }.prefix(4).map {
                    MusicResult(id: $0.uri, kind: .artist, title: $0.name, subtitle: "Artist", imageURL: Self.smallest($0.images))
                } ?? []
                more += page.playlists?.items.compactMap { $0 }.prefix(6).map { p in
                    let owner = p.owner?.display_name ?? ""
                    return MusicResult(id: p.uri, kind: .playlist, title: p.name,
                                       subtitle: owner.isEmpty ? "Playlist" : "Playlist · " + owner,
                                       imageURL: Self.smallest(p.images))
                } ?? []
                more += page.albums?.items.compactMap { $0 }.prefix(6).map { a in
                    MusicResult(id: a.uri, kind: .album, title: a.name,
                                subtitle: "Album · " + (a.artists ?? []).map(\.name).joined(separator: ", "),
                                imageURL: Self.smallest(a.images))
                } ?? []
                others = more
                error = songs.isEmpty && others.isEmpty ? "Nothing found." : nil
            case 401:
                error = "Spotify's login ran out. Renewing it…"
                onExpired?()
            case 403:
                error = "Search isn't allowed for your Spotify app yet. On developer.spotify.com, open your app's settings and tick Web API."
            case 429:
                error = "Spotify is busy. Try again in a minute."
            default:
                error = "Search didn't work (error \(status))."
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled { self.error = "No connection. Check your mobile data." }
        }
        if !Task.isCancelled { searching = false }
    }

    /// The smallest picture that is still sharp at 120 points.
    private static func smallest(_ images: [Image]?) -> URL? {
        let sorted = (images ?? []).sorted { ($0.width ?? 0) < ($1.width ?? 0) }
        let pick = sorted.first { ($0.width ?? 0) >= 160 } ?? sorted.last
        return pick.flatMap { URL(string: $0.url) }
    }

    // MARK: Web API shapes (only the fields we use)

    private struct Page: Decodable {
        let tracks: List<Track>?
        let artists: List<Artist>?
        let albums: List<Album>?
        let playlists: List<Playlist>?
    }
    private struct List<T: Decodable>: Decodable { let items: [T?] }   // Spotify can send null items
    private struct Image: Decodable { let url: String; let width: Int? }
    private struct Named: Decodable { let name: String }
    private struct Owner: Decodable { let display_name: String? }
    private struct Track: Decodable { let uri: String; let name: String; let artists: [Named]?; let album: AlbumRef? }
    private struct AlbumRef: Decodable { let images: [Image]? }
    private struct Artist: Decodable { let uri: String; let name: String; let images: [Image]? }
    private struct Album: Decodable { let uri: String; let name: String; let artists: [Named]?; let images: [Image]? }
    private struct Playlist: Decodable { let uri: String; let name: String; let owner: Owner?; let images: [Image]? }
}
