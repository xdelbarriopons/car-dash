import MapKit
import SwiftUI
import UIKit

/// A full-screen search page in Car Dash's own style: a big field at the top and large results
/// above the keyboard. Used for places (maps) and for music.
struct SearchOverlay<Results: View>: View {
    let placeholder: String
    let symbol: String
    @Binding var text: String
    var busy = false
    let onCancel: () -> Void
    var onSubmit: () -> Void = {}
    @ViewBuilder let results: () -> Results
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(placeholder, text: $text)
                        .font(.title3.weight(.medium))
                        .focused($focused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .onSubmit(onSubmit)
                    if busy { ProgressView() }
                    if !text.isEmpty {
                        Button { text = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 40, height: 40)
                        }
                        .accessibilityLabel("Clear")
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(Color.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                Button("Cancel", action: onCancel)
                    .font(.headline)
                    .frame(minWidth: 70, minHeight: 56)
            }

            results()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 1))
        .frame(maxWidth: 820)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.black.opacity(0.6).ignoresSafeArea())
        .onAppear { focused = true }
    }
}

/// One big result row: an icon or picture, two lines of text, and an action mark on the right.
struct ResultRow<Leading: View>: View {
    let title: String
    let subtitle: String
    let trailing: String
    let action: () -> Void
    @ViewBuilder let leading: () -> Leading

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: trailing)
                    .font(.title)
                    .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 62)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

/// Where to? Apple Maps search, with your recent places when the field is empty.
struct PlaceSearchView: View {
    @EnvironmentObject private var maps: MapController
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var location: LocationService
    let close: () -> Void
    @StateObject private var search = PlacesSearch()
    @State private var text = ""
    @State private var resolving = false

    var body: some View {
        SearchOverlay(placeholder: "Where to?", symbol: "magnifyingglass", text: $text,
                      busy: search.searching || resolving, onCancel: close,
                      onSubmit: { if let first = search.results.first { pick(first) } }) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if text.trimmingCharacters(in: .whitespaces).count < 2 {
                        if settings.recentPlaces.isEmpty {
                            hint("Type a place, address or business.")
                        } else {
                            header("Recent")
                            ForEach(settings.recentPlaces) { place in
                                HStack(spacing: 8) {
                                    ResultRow(title: place.title, subtitle: place.subtitle,
                                              trailing: "arrow.triangle.turn.up.right.circle.fill",
                                              action: { go(place) }) {
                                        icon("clock.fill", .gray)
                                    }
                                    handoffMenu(place)
                                }
                            }
                        }
                    } else {
                        if let error = search.error { hint(error) }
                        ForEach(search.results, id: \.self) { result in
                            ResultRow(title: result.title, subtitle: result.subtitle,
                                      trailing: "arrow.triangle.turn.up.right.circle.fill",
                                      action: { pick(result) }) {
                                icon("mappin.circle.fill", .red)
                            }
                            .disabled(resolving)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onChange(of: text) { _, newValue in
            search.search(newValue, near: location.location)
        }
    }

    private func icon(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol)
            .font(.title2)
            .foregroundStyle(color)
            .frame(width: 36)
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .padding(.top, 4)
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(.secondary)
            .padding(.top, 8)
    }

    /// Open a recent place in Waze or Google Maps instead.
    private func handoffMenu(_ place: SavedPlace) -> some View {
        Menu {
            Button("Open in Waze") { open("waze://?ll=\(place.latitude),\(place.longitude)&navigate=yes") }
            Button("Open in Google Maps") {
                open("comgooglemaps://?daddr=\(place.latitude),\(place.longitude)&directionsmode=driving")
            }
            Button("Remove from recents", role: .destructive) {
                settings.recentPlaces.removeAll { $0.id == place.id }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .frame(width: 62, height: 62)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .accessibilityLabel("More options for \(place.title)")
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
        close()
    }
}
