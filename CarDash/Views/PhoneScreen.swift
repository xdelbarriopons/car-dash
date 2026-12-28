import Contacts
import SwiftUI
import UIKit

/// One person from the iPhone's contacts, with their phone numbers.
struct ContactEntry: Identifiable, Hashable {
    struct Number: Hashable {
        let label: String
        let value: String
    }
    let id: String
    let name: String
    let numbers: [Number]
    let thumbnail: Data?
}

/// Reads your contacts so they can be shown in Car Dash's own big list (with your permission).
@MainActor
final class ContactBook: ObservableObject {
    enum Access { case unknown, allowed, denied }

    @Published private(set) var access: Access = .unknown
    @Published private(set) var contacts: [ContactEntry] = []
    @Published private(set) var loading = false
    @Published private(set) var askingUpright = false

    init() {
        refreshAccess()
    }

    func refreshAccess() {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized, .limited: access = .allowed
        case .denied, .restricted: access = .denied
        default: access = .unknown
        }
    }

    /// Asks for permission the first time, then loads everyone with a phone number.
    func load() {
        guard !loading else { return }
        loading = true
        Task {
            if access == .unknown {
                // iOS's permission sheet only fits upright, so turn the app upright while it's on screen.
                askingUpright = true
                AppDelegate.lock(.portrait)
                try? await Task.sleep(nanoseconds: 700_000_000)
                let granted = (try? await CNContactStore().requestAccess(for: .contacts)) ?? false
                AppDelegate.lock(.landscape)
                askingUpright = false
                refreshAccess()
                if !granted && access != .allowed {
                    loading = false
                    return
                }
            }
            guard access == .allowed else {
                loading = false
                return
            }
            let list = await Task.detached(priority: .userInitiated) { Self.fetchAll() }.value
            contacts = list
            loading = false
        }
    }

    nonisolated private static func fetchAll() -> [ContactEntry] {
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        request.sortOrder = .userDefault
        var result: [ContactEntry] = []
        try? store.enumerateContacts(with: request) { contact, _ in
            guard !contact.phoneNumbers.isEmpty else { return }
            var name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
            if name.isEmpty { name = contact.organizationName }
            let numbers = contact.phoneNumbers.map { item in
                ContactEntry.Number(
                    label: item.label.map { CNLabeledValue<NSString>.localizedString(forLabel: $0) } ?? "phone",
                    value: item.value.stringValue)
            }
            if name.isEmpty { name = numbers.first?.value ?? "" }
            result.append(ContactEntry(id: contact.identifier, name: name, numbers: numbers,
                                       thumbnail: contact.thumbnailImageData))
        }
        return result
    }
}

/// Phone: recent calls and contacts as big buttons on the left, the keypad on the right.
struct PhoneScreen: View {
    enum PhoneTab: String, CaseIterable { case recents = "Recents", contacts = "Contacts" }

    @EnvironmentObject private var settings: AppSettings
    @StateObject private var book = ContactBook()
    @State private var tab: PhoneTab = .recents
    @State private var number = ""
    @State private var filter = ""
    @State private var expanded: String?

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 12) {
                people
                keypad
                    .frame(width: min(360, geo.size.width * 0.42))
            }
        }
        .onAppear {
            if settings.recents.isEmpty { tab = .contacts }
        }
        .onChange(of: tab) { _, newTab in
            if newTab == .contacts && book.access == .allowed && book.contacts.isEmpty { book.load() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            // Back from Settings: pick up the new permission straight away.
            book.refreshAccess()
            if tab == .contacts && book.access == .allowed && book.contacts.isEmpty { book.load() }
        }
        .task {
            if tab == .contacts && book.access == .allowed { book.load() }
        }
    }

    // MARK: Left side

    private var people: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                ForEach(PhoneTab.allCases, id: \.self) { t in
                    Button { tab = t } label: {
                        Text(t.rawValue)
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(tab == t ? Color.black : Color.primary)
                            .background(tab == t ? Color.white : Color.clear, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(4)
            .background(Color.raised, in: Capsule())

            switch tab {
            case .recents: recentsList
            case .contacts: contactsList
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .glassCard()
    }

    private var recentsList: some View {
        Group {
            if settings.recents.isEmpty {
                emptyState("clock", "No recent calls",
                           "Calls you start from Car Dash show here. iOS doesn't let apps read the Phone app's history.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(settings.recents) { recent in
                            Button { call(recent.number, name: recent.name) } label: {
                                HStack(spacing: 12) {
                                    Avatar(name: recent.name ?? "#", image: nil, size: 44)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(recent.name ?? recent.number).font(.headline).lineLimit(1)
                                        Text(recent.date.formatted(.relative(presentation: .named)))
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 6)
                                    callMark
                                }
                                .padding(.horizontal, 12)
                                .frame(minHeight: 62)
                                .background(Color.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(PressStyle())
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
        }
    }

    private var contactsList: some View {
        Group {
            switch book.access {
            case .denied:
                VStack(spacing: 14) {
                    emptyState("person.crop.circle.badge.xmark", "Contacts are off for Car Dash",
                                "Turn them on: Open Settings, then Contacts › Full Access.")
                    BigButton(title: "Open Settings") { openSettings() }
                }
            case .unknown where !book.loading:
                VStack(spacing: 14) {
                    emptyState("person.2.fill", "Show your contacts here",
                                "Tap Allow Contacts. Car Dash turns upright for a moment so iOS's question fits, then goes back sideways. Choose Full Access.")
                    BigButton(title: "Allow Contacts") { book.load() }
                }
            default:
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search contacts", text: $filter)
                            .font(.headline)
                            .autocorrectionDisabled()
                        if !filter.isEmpty {
                            Button { filter = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Color.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    if book.loading && book.contacts.isEmpty {
                        ProgressView().frame(maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 8) {
                                ForEach(filteredContacts) { contact in
                                    contactRow(contact)
                                }
                            }
                        }
                        .scrollDismissesKeyboard(.immediately)
                    }
                }
            }
        }
    }

    private var filteredContacts: [ContactEntry] {
        let q = filter.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return book.contacts }
        let digits = PhoneNumber.digits(q)
        return book.contacts.filter { c in
            c.name.localizedCaseInsensitiveContains(q)
                || (!digits.isEmpty && c.numbers.contains { PhoneNumber.digits($0.value).contains(digits) })
        }
    }

    /// One number calls straight away; several open up so you can pick one.
    private func contactRow(_ contact: ContactEntry) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    if contact.numbers.count == 1 {
                        call(contact.numbers[0].value, name: contact.name)
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            expanded = expanded == contact.id ? nil : contact.id
                        }
                    }
                } label: {
                    HStack(spacing: 12) {
                        Avatar(name: contact.name, image: contact.thumbnail, size: 44)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(contact.name).font(.headline).lineLimit(1)
                            Text(contact.numbers.count == 1 ? contact.numbers[0].label : "\(contact.numbers.count) numbers")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 6)
                        if contact.numbers.count == 1 {
                            callMark
                        } else {
                            Image(systemName: expanded == contact.id ? "chevron.up" : "chevron.down")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 62)
                    .background(Color.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(.primary)
            }

            if expanded == contact.id && contact.numbers.count > 1 {
                ForEach(contact.numbers, id: \.self) { n in
                    HStack(spacing: 8) {
                        Button { call(n.value, name: contact.name) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(n.label).font(.subheadline).foregroundStyle(.secondary)
                                    Text(n.value).font(.headline).monospacedDigit()
                                }
                                Spacer()
                                callMark
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 56)
                            .background(Color.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .foregroundStyle(.primary)
                    }
                    .padding(.leading, 30)
                    .transition(.opacity)
                }
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    private var callMark: some View {
        Image(systemName: "phone.fill")
            .font(.headline)
            .foregroundStyle(.white)
            .frame(width: 38, height: 38)
            .background(Color.callGreen, in: Circle())
    }

    private func emptyState(_ symbol: String, _ title: String, _ detail: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(title).font(.title3.weight(.bold))
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Keypad

    private let keys: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["*", "0", "#"]]

    private var keypad: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Text(number.isEmpty ? "Enter a number" : number)
                    .font(.system(size: number.isEmpty ? 20 : 30, weight: .semibold, design: .rounded))
                    .foregroundStyle(number.isEmpty ? Color.secondary : Color.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .truncationMode(.head)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                if !number.isEmpty {
                    Button {
                        if !number.isEmpty { number.removeLast() }
                    } label: {
                        Image(systemName: "delete.left.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(width: 48, height: 48)
                    }
                    .simultaneousGesture(LongPressGesture().onEnded { _ in number = "" })
                    .accessibilityLabel("Delete")
                }
            }
            .frame(height: 48)

            ForEach(keys, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        Text(key)
                            .font(.system(size: 28, weight: .medium, design: .rounded))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contentShape(Rectangle())
                            .onTapGesture { number.append(key) }
                            // Hold 0 for "+" (international numbers).
                            .onLongPressGesture(minimumDuration: 0.5) { number.append(key == "0" ? "+" : key) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(key)
                    }
                }
            }

            Button {
                call(number, name: nil)
            } label: {
                Label("Call", systemImage: "phone.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.callGreen.opacity(number.isEmpty ? 0.4 : 1),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .disabled(number.isEmpty)
        }
        .padding(14)
        .frame(maxHeight: .infinity)
        .glassCard()
    }

    private func call(_ raw: String, name: String?) {
        let digits = PhoneNumber.digits(raw)
        guard !digits.isEmpty,
              let url = URL(string: "tel://" + digits.replacingOccurrences(of: "#", with: "%23")) else { return }
        settings.logCall(number: raw, name: name ?? settings.name(for: raw))
        UIApplication.shared.open(url)
        number = ""
    }
}

/// A round picture of the person, or their initials.
struct Avatar: View {
    let name: String
    let image: Data?
    let size: CGFloat

    var body: some View {
        Group {
            if let image, let ui = UIImage(data: image) {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(LinearGradient(colors: [Color(white: 0.45), Color(white: 0.28)],
                                               startPoint: .top, endPoint: .bottom))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }.joined()
        return letters.isEmpty ? "#" : letters.uppercased()
    }
}
