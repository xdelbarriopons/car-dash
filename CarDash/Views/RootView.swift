import SwiftUI

enum Screen: Hashable {
    case home, music, phone, apps, settings, weather
}

struct RootView: View {
    @State private var screen: Screen = .home
    @State private var mapExpanded = false

    var body: some View {
        GeometryReader { geo in
            // Spotify gets a wide column: big controls and playlist covers you can hit while driving.
            let side = min(400, max(290, geo.size.width * 0.36))
            HStack(spacing: 12) {
                DockView(screen: $screen)

                ZStack {
                    // The dashboard stays loaded underneath every other screen,
                    // so the map and any route keep running.
                    HStack(spacing: 12) {
                        MapPanel(expanded: $mapExpanded)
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
                            case .music: MusicScreen(openSettings: { screen = .settings })
                            case .phone: PhoneScreen()
                            case .apps: LauncherScreen(screen: $screen)
                            case .settings: SettingsScreen()
                            case .weather:
                                WeatherCard()
                                    .frame(maxWidth: 440)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .background(Wallpaper().ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }
}
