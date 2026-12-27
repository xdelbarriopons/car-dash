import SwiftUI

enum Screen: Hashable {
    case home, music, phone, settings
}

/// Full-screen searches that open over everything, above the keyboard.
enum SearchPage: Hashable {
    case places, music
}

struct RootView: View {
    @State private var screen: Screen = .home
    @State private var mapExpanded = false
    @State private var searchPage: SearchPage?

    var body: some View {
        ZStack {
            GeometryReader { geo in
                // Spotify gets a wide column: big controls and playlist covers you can hit while driving.
                let side = min(400, max(290, geo.size.width * 0.36))
                HStack(spacing: 12) {
                    DockView(screen: $screen)

                    ZStack {
                        // The dashboard stays loaded underneath every other screen,
                        // so the map and any route keep running.
                        HStack(spacing: 12) {
                            MapPanel(expanded: $mapExpanded, openSearch: { searchPage = .places })
                            if !mapExpanded {
                                MusicCard(open: { screen = .music }, openSettings: { screen = .settings })
                                    .frame(width: side)
                                    .transition(.move(edge: .trailing).combined(with: .opacity))
                            }
                        }
                        .opacity(screen == .home ? 1 : 0)
                        .allowsHitTesting(screen == .home)

                        if screen != .home {
                            Group {
                                switch screen {
                                case .music:
                                    MusicScreen(openSettings: { screen = .settings },
                                                openSearch: { searchPage = .music })
                                case .phone: PhoneScreen()
                                case .settings: SettingsScreen()
                                case .home: EmptyView()
                                }
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        }
                    }
                }
                // Same gap above and below: the bottom safe area (home bar) is ignored so it isn't
                // added to the bottom only, which made the dashboard sit off-centre.
                .padding(.vertical, 10)
                .animation(.spring(duration: 0.35), value: screen)
                .animation(.spring(duration: 0.35), value: mapExpanded)
            }
            .ignoresSafeArea(.container, edges: .vertical)
            // The keyboard never squashes the dashboard; searches open in their own page instead.
            .ignoresSafeArea(.keyboard)

            if let page = searchPage {
                Group {
                    switch page {
                    case .places: PlaceSearchView(close: { searchPage = nil })
                    case .music: MusicSearchView(close: { searchPage = nil })
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: searchPage)
        .background(Wallpaper().ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }
}
