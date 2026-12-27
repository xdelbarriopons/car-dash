import SwiftUI
import UIKit

// MARK: Background and cards

/// One background design for the dashboard.
struct WallpaperStyle: Identifiable {
    enum Kind {
        case artwork                                   // the song's cover, blurred
        case solid(Color)
        case linear([Color], UnitPoint, UnitPoint)
        case radial(Color, Color, UnitPoint)           // a soft glow of the first colour
        case mesh([Color])                             // 3 x 3 colours
        case carbon(Color)                             // woven carbon-fibre look with a colour glow
        case stripes(Color, Color)                     // dark base with two diagonal stripes
    }
    let id: String
    let name: String
    let group: String
    let kind: Kind

    static func c(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let all: [WallpaperStyle] = [
        WallpaperStyle(id: "artwork", name: "Song artwork", group: "Music", kind: .artwork),

        // Inspired by a Bengal yellow Ibiza Cupra with a black and red cabin.
        WallpaperStyle(id: "bengal", name: "Bengal", group: "Your Cupra", kind: .radial(c(0xF2B705), c(0x0B0B0C), .bottomLeading)),
        WallpaperStyle(id: "bengal-dusk", name: "Bengal dusk", group: "Your Cupra",
                       kind: .mesh([c(0x14110A), c(0x1C1609), c(0x0C0C0D),
                                    c(0x6B4A00), c(0x3A2A06), c(0x121113),
                                    c(0xF2B705), c(0xC98A00), c(0x2A1C05)])),
        WallpaperStyle(id: "cabin", name: "Cabin", group: "Your Cupra",
                       kind: .mesh([c(0x0B0B0C), c(0x151517), c(0x2A0709),
                                    c(0x111113), c(0x1A0A0B), c(0x6E0F14),
                                    c(0x0A0A0B), c(0x2B0B0D), c(0xB3121B)])),
        WallpaperStyle(id: "cupra-red", name: "Red stitch", group: "Your Cupra", kind: .radial(c(0xC8141E), c(0x0A0A0B), .topTrailing)),
        WallpaperStyle(id: "carbon-yellow", name: "Carbon yellow", group: "Your Cupra", kind: .carbon(c(0xF2B705))),
        WallpaperStyle(id: "carbon-red", name: "Carbon red", group: "Your Cupra", kind: .carbon(c(0xC8141E))),
        WallpaperStyle(id: "stripes", name: "Rally stripes", group: "Your Cupra", kind: .stripes(c(0x121214), c(0xF2B705))),
        WallpaperStyle(id: "stripes-red", name: "Red stripes", group: "Your Cupra", kind: .stripes(c(0x121214), c(0xC8141E))),
        WallpaperStyle(id: "sun", name: "Yellow and black", group: "Your Cupra",
                       kind: .linear([c(0xF7C21B), c(0xD99A00), c(0x1A1405), c(0x0B0B0C)], .topLeading, .bottomTrailing)),

        // Calm and neutral.
        WallpaperStyle(id: "graphite", name: "Graphite", group: "Neutral", kind: .solid(c(0x2C2D31))),
        WallpaperStyle(id: "black", name: "Black", group: "Neutral", kind: .solid(c(0x0A0A0B))),
        WallpaperStyle(id: "space", name: "Space grey", group: "Neutral", kind: .linear([c(0x3A3B40), c(0x1C1C1F)], .top, .bottom)),
        WallpaperStyle(id: "silver", name: "Silver", group: "Neutral", kind: .linear([c(0xD9DCE1), c(0x9EA3AB)], .topLeading, .bottomTrailing)),
        WallpaperStyle(id: "sand", name: "Sand", group: "Neutral", kind: .linear([c(0xE8DCC8), c(0xB9A585)], .top, .bottom)),
        WallpaperStyle(id: "carbon", name: "Carbon", group: "Neutral", kind: .carbon(c(0x6B7280))),

        // Colour.
        WallpaperStyle(id: "midnight", name: "Midnight", group: "Colour",
                       kind: .mesh([c(0x0B1026), c(0x121A3D), c(0x1B1340),
                                    c(0x0E1A44), c(0x23307A), c(0x2A1B5C),
                                    c(0x070B1C), c(0x111A3A), c(0x0D0B24)])),
        WallpaperStyle(id: "ocean", name: "Ocean", group: "Colour",
                       kind: .mesh([c(0x0A3D62), c(0x0E5A8A), c(0x1B8CB8),
                                    c(0x063047), c(0x0F6E8C), c(0x2BB3C0),
                                    c(0x041F30), c(0x0A4A63), c(0x1A9AA8)])),
        WallpaperStyle(id: "aurora", name: "Aurora", group: "Colour",
                       kind: .mesh([c(0x061A1A), c(0x0B3B34), c(0x1D1446),
                                    c(0x0F5E4A), c(0x1FA37A), c(0x4B2C8F),
                                    c(0x07201C), c(0x0D3F3A), c(0x241552)])),
        WallpaperStyle(id: "sunset", name: "Sunset", group: "Colour",
                       kind: .mesh([c(0x2B1055), c(0x7A1F6E), c(0xC2416B),
                                    c(0x5A1A63), c(0xD9534F), c(0xF08A4B),
                                    c(0x3B0F45), c(0xB33A5A), c(0xF6B352)])),
        WallpaperStyle(id: "forest", name: "Forest", group: "Colour", kind: .linear([c(0x1F3D2B), c(0x0C1A12)], .top, .bottom)),
        WallpaperStyle(id: "lavender", name: "Lavender", group: "Colour",
                       kind: .linear([c(0xB8A9E6), c(0x7F6BC4), c(0x4B3C8C)], .topLeading, .bottomTrailing)),
        WallpaperStyle(id: "ember", name: "Ember", group: "Colour", kind: .radial(c(0xE4572E), c(0x160806), .bottom)),
        WallpaperStyle(id: "mint", name: "Mint", group: "Colour", kind: .linear([c(0xBFE8D8), c(0x5FB79A)], .top, .bottom)),
        WallpaperStyle(id: "blue", name: "Classic blue", group: "Colour",
                       kind: .mesh([c(0x2A6BDB), c(0x94E0D1), c(0xCCEDF2),
                                    c(0x338CD9), c(0x8CDBDB), c(0x9ED1F2),
                                    c(0x1F5CCC), c(0x5C9EEB), c(0x2454C7)]))
    ]

    static func find(_ id: String) -> WallpaperStyle { all.first { $0.id == id } ?? all[0] }
}

/// Draws a wallpaper design at any size (full screen, or a small preview in Settings).
struct WallpaperFill: View {
    @EnvironmentObject private var spotify: SpotifyController
    let style: WallpaperStyle
    var blur: CGFloat = 70

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch style.kind {
                case .artwork:
                    WallpaperStyle.c(0x2C2D31)
                    if let art = spotify.artwork {
                        Image(uiImage: art)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(1.5)          // keeps the soft blurred edges off-screen
                            .blur(radius: blur, opaque: true)
                            .saturation(1.25)
                            .overlay(Color.black.opacity(0.32))
                            .id(art)
                            .transition(.opacity)
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: min(geo.size.width, geo.size.height) * 0.3, weight: .semibold))
                            .foregroundStyle(.white.opacity(blur < 40 ? 0.6 : 0))
                    }
                case .solid(let color):
                    color
                case .linear(let colors, let start, let end):
                    LinearGradient(colors: colors, startPoint: start, endPoint: end)
                case .radial(let glow, let base, let center):
                    ZStack {
                        base
                        RadialGradient(colors: [glow.opacity(0.85), glow.opacity(0.25), .clear], center: center,
                                       startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.75)
                    }
                case .mesh(let colors):
                    MeshGradient(width: 3, height: 3,
                                 points: [
                                    SIMD2<Float>(0, 0), SIMD2<Float>(0.5, 0), SIMD2<Float>(1, 0),
                                    SIMD2<Float>(0, 0.5), SIMD2<Float>(0.55, 0.45), SIMD2<Float>(1, 0.5),
                                    SIMD2<Float>(0, 1), SIMD2<Float>(0.5, 1), SIMD2<Float>(1, 1)
                                 ],
                                 colors: colors)
                case .carbon(let glow):
                    CarbonFibre(glow: glow)
                case .stripes(let base, let stripe):
                    ZStack {
                        base
                        LinearGradient(colors: [.white.opacity(0.06), .clear], startPoint: .top, endPoint: .bottom)
                        HStack(spacing: geo.size.width * 0.025) {
                            stripe.frame(width: geo.size.width * 0.07)
                            stripe.frame(width: geo.size.width * 0.07)
                        }
                        .frame(height: geo.size.height * 3)
                        .rotationEffect(.degrees(28))
                        .offset(x: geo.size.width * 0.18)
                        .opacity(0.9)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .animation(.easeInOut(duration: 1.0), value: spotify.artwork)
    }
}

/// A woven carbon-fibre pattern, drawn on the phone, with a soft colour glow.
struct CarbonFibre: View {
    let glow: Color

    var body: some View {
        ZStack {
            Canvas { context, size in
                let cell: CGFloat = 8
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.07)))
                var y: CGFloat = 0
                var row = 0
                while y < size.height {
                    var x: CGFloat = 0
                    var col = 0
                    while x < size.width {
                        let horizontal = (row + col) % 2 == 0
                        let rect = CGRect(x: x, y: y, width: cell, height: cell)
                        let shade = Gradient(colors: [Color(white: 0.16), Color(white: 0.09)])
                        context.fill(Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 1.5),
                                     with: .linearGradient(shade,
                                                           startPoint: horizontal ? CGPoint(x: rect.minX, y: rect.midY) : CGPoint(x: rect.midX, y: rect.minY),
                                                           endPoint: horizontal ? CGPoint(x: rect.maxX, y: rect.midY) : CGPoint(x: rect.midX, y: rect.maxY)))
                        x += cell
                        col += 1
                    }
                    y += cell
                    row += 1
                }
            }
            RadialGradient(colors: [glow.opacity(0.45), .clear], center: .bottomLeading, startRadius: 0, endRadius: 700)
            LinearGradient(colors: [.white.opacity(0.05), .clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
        }
    }
}

/// The dashboard wallpaper: whichever design is chosen in Settings.
struct Wallpaper: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        WallpaperFill(style: WallpaperStyle.find(settings.wallpaper))
            .animation(.easeInOut(duration: 0.4), value: settings.wallpaper)
    }
}

/// Tap-to-choose previews of every design, grouped, for Settings.
struct WallpaperPicker: View {
    @EnvironmentObject private var settings: AppSettings
    private var groups: [String] {
        var seen = Set<String>()
        return WallpaperStyle.all.map(\.group).filter { seen.insert($0).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(groups, id: \.self) { group in
                Text(group).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 12) {
                    ForEach(WallpaperStyle.all.filter { $0.group == group }) { style in
                        let on = settings.wallpaper == style.id
                        Button { settings.wallpaper = style.id } label: {
                            VStack(spacing: 5) {
                                WallpaperFill(style: style, blur: 14)
                                    .frame(height: 58)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(on ? Color.accentColor : Color.black.opacity(0.1), lineWidth: on ? 3 : 1))
                                Text(style.name)
                                    .font(.caption.weight(on ? .bold : .regular))
                                    .lineLimit(1)
                                    .foregroundStyle(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(style.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
}

extension Color {
    /// A light button or row sitting on a glass card.
    static let raised = Color.white.opacity(0.35)
    /// A result row on the search page.
    static let card = Color.white.opacity(0.55)
}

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

    static let home = TileStyle(symbol: "rectangle.split.2x1.fill",
                                colors: [Color(red: 0.98, green: 0.98, blue: 1.0), Color(red: 0.84, green: 0.86, blue: 0.90)],
                                tint: Color(red: 0.22, green: 0.24, blue: 0.30))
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
