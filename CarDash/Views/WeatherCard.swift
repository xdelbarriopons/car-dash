import SwiftUI

struct WeatherCard: View {
    @EnvironmentObject private var weather: WeatherService

    var body: some View {
        VStack(spacing: 4) {
            TimelineView(.everyMinute) { context in
                Text(context.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).year()))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            if let t = weather.temperature {
                HStack(spacing: 8) {
                    Image(systemName: weather.condition.symbol)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 34))
                    Text("\(Int(t.rounded()))°")
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Text(weather.condition.text)
                    .font(.subheadline.weight(.semibold))
            } else {
                Text(weather.failed ? "Weather unavailable" : "Waiting for location…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            }
            if !weather.place.isEmpty {
                Label(weather.place, systemImage: "location.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Text("Weather by Open-Meteo.com")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}
