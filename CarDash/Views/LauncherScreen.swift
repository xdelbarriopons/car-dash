import SwiftUI
import UIKit

struct LauncherScreen: View {
    @Binding var screen: Screen

    private struct Item: Identifiable {
        let id: String
        let style: TileStyle
        let action: Action
    }

    private enum Action {
        case screen(Screen)
        case url(String)
    }

    private static let items: [Item] = {
        [
            Item(id: "Weather", style: .weather, action: .screen(.weather)),
            Item(id: "Google Maps", style: .googleMaps, action: .url("comgooglemaps://")),
            Item(id: "Spotify", style: .spotifyApp, action: .url("spotify:")),
            Item(id: "Messages", style: .messages, action: .url("sms:")),
            Item(id: "Music", style: .music, action: .screen(.music)),
            Item(id: "Phone", style: .phone, action: .screen(.phone)),
            Item(id: "Waze", style: .waze, action: .url("waze://")),
            Item(id: "Settings", style: .settings, action: .screen(.settings))
        ]
    }()

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 28) {
            ForEach(Self.items) { item in
                Button {
                    switch item.action {
                    case .screen(let s): screen = s
                    case .url(let s): if let url = URL(string: s) { UIApplication.shared.open(url) }
                    }
                } label: {
                    VStack(spacing: 8) {
                        AppTile(style: item.style, size: 84)
                        Text(item.id)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
