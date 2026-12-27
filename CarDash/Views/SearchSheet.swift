import MapKit
import SwiftUI
import UIKit

struct SearchSheet: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var search = PlacesSearch()
    @State private var text = ""
    @State private var resolving = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Where to?", text: $text)
                        .font(.title3)
                        .focused($focused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .onSubmit {
                            if let first = search.results.first { pick(first) }
                        }
                    if search.searching || resolving { ProgressView() }
                    if !text.isEmpty {
                        Button { text = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 52)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button("Cancel") { dismiss() }
                    .font(.headline)
                    .frame(minHeight: 44)
            }

            List {
                if text.trimmingCharacters(in: .whitespaces).count < 2 {
                    if settings.recentPlaces.isEmpty {
                        Text("Type a place, address or business.")
                            .foregroundStyle(.secondary)
                    } else {
                        Section("Recent") {
                            ForEach(settings.recentPlaces) { place in
                                row(place.title, place.subtitle, symbol: "clock.fill", color: .gray) { go(place) }
                                    .swipeActions { handoff(place) }
                            }
                        }
                    }
                } else {
                    if let error = search.error {
                        Text(error).foregroundStyle(.secondary)
                    }
                    ForEach(search.results, id: \.self) { result in
                        row(result.title, result.subtitle, symbol: "mappin.circle.fill", color: .red) { pick(result) }
                    }
                }
            }
            .listStyle(.plain)

            Text("Swipe a recent place left to open it in Waze or Google Maps instead.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .onAppear { focused = true }
        .onChange(of: text) { _, newValue in
            search.search(newValue, near: location.location)
        }
    }

    private func row(_ title: String, _ subtitle: String, symbol: String, color: Color,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                    .font(.title)
                    .foregroundStyle(.blue)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(resolving)
    }

    @ViewBuilder
    private func handoff(_ place: SavedPlace) -> some View {
        Button("Waze") {
            open("waze://?ll=\(place.latitude),\(place.longitude)&navigate=yes")
        }
        .tint(.cyan)
        Button("Google Maps") {
            open("comgooglemaps://?daddr=\(place.latitude),\(place.longitude)&directionsmode=driving")
        }
        .tint(.green)
    }

    private func open(_ link: String) {
        if let url = URL(string: link) { UIApplication.shared.open(url) }
    }

    private func pick(_ result: MKLocalSearchCompletion) {
        resolving = true
        Task {
            let place = await search.resolve(result)
            resolving = false
            if let place {
                go(place)
            } else {
                search.error = "Couldn't find that place. Try another result."
            }
        }
    }

    private func go(_ place: SavedPlace) {
        settings.remember(place)
        maps.simulate = settings.simulateDriving
        maps.navigate(to: place)
        dismiss()
    }
}
