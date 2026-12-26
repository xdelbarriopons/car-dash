import SwiftUI

struct SearchSheet: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var search = PlacesSearch()
    @State private var text = ""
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
                            if let first = search.results.first { go(first) }
                        }
                    if search.searching { ProgressView() }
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
                            ForEach(settings.recentPlaces) { row($0, symbol: "clock.fill", color: .gray) }
                        }
                    }
                } else {
                    if let error = search.error {
                        Text(error).foregroundStyle(.secondary)
                    }
                    ForEach(search.results) { row($0, symbol: "mappin.circle.fill", color: .red) }
                }
            }
            .listStyle(.plain)
        }
        .padding(16)
        .onAppear { focused = true }
        .onChange(of: text) { _, newValue in
            search.search(newValue, key: settings.googleKey, near: location.location)
        }
    }

    private func row(_ place: SavedPlace, symbol: String, color: Color) -> some View {
        Button {
            go(place)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.title).font(.headline).foregroundStyle(.primary)
                    if !place.subtitle.isEmpty {
                        Text(place.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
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
    }

    private func go(_ place: SavedPlace) {
        settings.remember(place)
        location.requestAlways()
        maps.simulate = settings.simulateDriving
        maps.navigate(to: place)
        dismiss()
    }
}
