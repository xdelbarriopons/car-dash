import SwiftUI
import UIKit

// MARK: Wallpaper

struct Wallpaper: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        MeshGradient(
            width: 3, height: 3,
            points: [
                SIMD2<Float>(0, 0), SIMD2<Float>(0.55, 0), SIMD2<Float>(1, 0),
                SIMD2<Float>(0, 0.5), SIMD2<Float>(0.62, 0.42), SIMD2<Float>(1, 0.55),
                SIMD2<Float>(0, 1), SIMD2<Float>(0.45, 1), SIMD2<Float>(1, 1)
            ],
            colors: scheme == .dark ? Self.night : Self.day
        )
    }

    private static let day: [Color] = [
        Color(red: 0.16, green: 0.42, blue: 0.86), Color(red: 0.58, green: 0.88, blue: 0.82), Color(red: 0.80, green: 0.93, blue: 0.95),
        Color(red: 0.20, green: 0.55, blue: 0.85), Color(red: 0.55, green: 0.86, blue: 0.86), Color(red: 0.62, green: 0.82, blue: 0.95),
        Color(red: 0.12, green: 0.36, blue: 0.80), Color(red: 0.36, green: 0.62, blue: 0.92), Color(red: 0.14, green: 0.33, blue: 0.78)
    ]

    private static let night: [Color] = [
        Color(red: 0.03, green: 0.10, blue: 0.24), Color(red: 0.04, green: 0.25, blue: 0.29), Color(red: 0.06, green: 0.18, blue: 0.27),
        Color(red: 0.04, green: 0.14, blue: 0.30), Color(red: 0.05, green: 0.24, blue: 0.30), Color(red: 0.06, green: 0.13, blue: 0.33),
        Color(red: 0.02, green: 0.07, blue: 0.20), Color(red: 0.05, green: 0.12, blue: 0.32), Color(red: 0.03, green: 0.06, blue: 0.22)
    ]
}

// MARK: Glass cards

extension View {
    func glassCard(_ radius: CGFloat = 30, thick: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background(thick ? AnyShapeStyle(Material.regularMaterial) : AnyShapeStyle(Material.ultraThinMaterial), in: shape)
            .overlay(shape.strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
    }
}

// MARK: App tiles (our own icons, not copies of other apps' icons)

struct TileStyle {
    let symbol: String
    let colors: [Color]
    var tint: Color = .white

    static let maps = TileStyle(symbol: "location.north.fill",
                                colors: [Color(red: 0.33, green: 0.83, blue: 0.62), Color(red: 0.13, green: 0.52, blue: 0.96)])
    static let music = TileStyle(symbol: "music.note",
                                 colors: [Color(red: 0.16, green: 0.18, blue: 0.17), Color(red: 0.05, green: 0.06, blue: 0.06)],
                                 tint: .spotifyGreen)
    static let phone = TileStyle(symbol: "phone.fill",
                                 colors: [Color(red: 0.42, green: 0.89, blue: 0.50), Color(red: 0.13, green: 0.70, blue: 0.29)])
    static let messages = TileStyle(symbol: "message.fill",
                                    colors: [Color(red: 0.45, green: 0.90, blue: 0.55), Color(red: 0.16, green: 0.72, blue: 0.33)])
    static let googleMaps = TileStyle(symbol: "map.fill",
                                      colors: [.white, Color(red: 0.90, green: 0.93, blue: 0.96)],
                                      tint: Color(red: 0.20, green: 0.55, blue: 0.30))
    static let spotifyApp = TileStyle(symbol: "dot.radiowaves.left.and.right",
                                      colors: [Color(red: 0.12, green: 0.86, blue: 0.40), Color(red: 0.05, green: 0.62, blue: 0.27)])
    static let waze = TileStyle(symbol: "car.fill",
                                colors: [Color(red: 0.45, green: 0.85, blue: 1.0), Color(red: 0.10, green: 0.58, blue: 0.88)])
    static let weather = TileStyle(symbol: "cloud.sun.fill",
                                   colors: [Color(red: 0.40, green: 0.72, blue: 1.0), Color(red: 0.16, green: 0.45, blue: 0.90)])
    static let settings = TileStyle(symbol: "gearshape.fill",
                                    colors: [Color(red: 0.62, green: 0.65, blue: 0.70), Color(red: 0.38, green: 0.41, blue: 0.47)])
}

struct AppTile: View {
    let style: TileStyle
    var size: CGFloat = 56

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(LinearGradient(colors: style.colors, startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: style.symbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(style.tint)
            )
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
    }
}

// MARK: Buttons

struct CircleButton: View {
    let symbol: String
    var size: CGFloat = 56
    var tint: Color = .primary
    let action: () -> Void

    init(_ symbol: String, size: CGFloat = 56, tint: Color = .primary, action: @escaping () -> Void) {
        self.symbol = symbol
        self.size = size
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(.regularMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct BigButton: View {
    let title: String
    var color: Color = .spotifyGreen
    var textColor: Color = .black
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(textColor)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }
}

extension Color {
    static let spotifyGreen = Color(red: 0.12, green: 0.84, blue: 0.38)
    static let callGreen = Color(red: 0.16, green: 0.75, blue: 0.33)
}

/// The view controller currently on screen, for presenting system pickers.
@MainActor
func topViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap { $0.windows }
        .first { $0.isKeyWindow }
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
}
