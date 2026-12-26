import SwiftUI

enum Screen: Hashable {
    case home, music, phone, apps, settings
}

struct RootView: View {
    @State private var screen: Screen = .home
    @State private var mapExpanded = false

    var body: some View {
        GeometryReader { geo in
            let side = min(300, max(220, geo.size.width * 0.27))
            HStack(spacing: 12) {
                DockView(screen: $screen)

                ZStack {
                    // The dashboard stays loaded underneath every other screen,
                    // so the map and any route keep running.
                    HStack(spacing: 12) {
                        MapPanel(expanded: $mapExpanded, openSettings: { screen = .settings })
                        if !mapExpanded {
                            VStack(spacing: 12) {
                                MusicCard(open: { screen = .music }, openSettings: { screen = .settings })
                                    .frame(maxHeight: .infinity)
                                WeatherCard()
                            }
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
                            case .home: EmptyView()
                            }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    }
                }
            }
            .padding(.vertical, 8)
            .animation(.spring(duration: 0.35), value: screen)
            .animation(.spring(duration: 0.35), value: mapExpanded)
        }
        .background(Wallpaper().ignoresSafeArea())
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }
}
