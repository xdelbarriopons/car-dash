import SwiftUI
import UIKit

struct DockView: View {
    @Binding var screen: Screen

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            BatteryIcon()
                .padding(.bottom, 2)

            VStack(spacing: 10) {
                dockButton(.home, .home, "Dashboard")
                dockButton(.maps, .map, "Map")
                dockButton(.music, .music, "Music")
                dockButton(.phone, .phone, "Phone")
            }

            Spacer(minLength: 2)

            Button {
                screen = screen == .settings ? .home : .settings
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 60, height: 46)
                    .background(screen == .settings ? Color.white.opacity(0.55) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Settings")
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .frame(width: 88)
        .frame(maxHeight: .infinity)
        .glassCard(32)
    }

    private func dockButton(_ style: TileStyle, _ target: Screen, _ name: String) -> some View {
        Button {
            screen = target
        } label: {
            AppTile(style: style, size: 50)
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Color(red: 0.35, green: 0.75, blue: 1.0), lineWidth: screen == target ? 3 : 0)
                )
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(name)
    }
}

struct BatteryIcon: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            let device = UIDevice.current
            let level = device.batteryLevel
            let charging = device.batteryState == .charging || device.batteryState == .full
            Image(systemName: Self.symbol(level: level, charging: charging))
                .font(.system(size: 22, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(level >= 0 && level < 0.2 && !charging ? Color.red : Color.primary)
                .accessibilityLabel(level >= 0 ? "Battery \(Int(level * 100)) percent" : "Battery")
        }
    }

    static func symbol(level: Float, charging: Bool) -> String {
        if charging { return "battery.100percent.bolt" }
        switch level {
        case ..<0: return "battery.100percent"
        case ..<0.13: return "battery.0percent"
        case ..<0.38: return "battery.25percent"
        case ..<0.63: return "battery.50percent"
        case ..<0.88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }
}
