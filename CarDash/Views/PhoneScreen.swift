import Contacts
import ContactsUI
import SwiftUI
import UIKit

/// Opens the iPhone's own contact picker. It needs no Contacts permission:
/// Car Dash only sees the one number you tap.
@MainActor
final class ContactPicker: NSObject, CNContactPickerDelegate {
    static let shared = ContactPicker()
    private var completion: ((String, String) -> Void)?

    func pick(_ completion: @escaping (_ name: String, _ number: String) -> Void) {
        let picker = CNContactPickerViewController()
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        picker.predicateForSelectionOfContact = NSPredicate(value: false)   // open the card, then tap a number
        picker.delegate = self
        self.completion = completion
        topViewController()?.present(picker, animated: true)
    }

    nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
        let name = CNContactFormatter.string(from: contactProperty.contact, style: .fullName) ?? ""
        let number = (contactProperty.value as? CNPhoneNumber)?.stringValue ?? ""
        Task { @MainActor in
            self.completion?(name, number)
            self.completion = nil
        }
    }

    nonisolated func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
        Task { @MainActor in self.completion = nil }
    }
}

struct PhoneScreen: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var number = ""

    var body: some View {
        HStack(spacing: 12) {
            favourites
            recents
            keypad
        }
    }

    // MARK: Favourites

    private var favourites: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Favourites").font(.title2.weight(.bold))
                Spacer()
                Button {
                    ContactPicker.shared.pick { name, number in
                        guard !number.isEmpty else { return }
                        settings.favourites.append(Favourite(name: name.isEmpty ? number : name, number: number))
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.bold))
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Add a favourite")
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(settings.favourites) { fav in
                        Button {
                            call(fav.number, name: fav.name)
                        } label: {
                            HStack(spacing: 12) {
                                Text(String(fav.name.prefix(1)).uppercased())
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(width: 42, height: 42)
                                    .background(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.42)],
                                                               startPoint: .top, endPoint: .bottom), in: Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(fav.name).font(.headline).lineLimit(1)
                                    Text(fav.number).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "phone.fill").foregroundStyle(Color.callGreen)
                            }
                            .padding(10)
                            .background(Color.white.opacity(0.35), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(PressStyle())
                        .foregroundStyle(.primary)
                        .contextMenu {
                            Button(role: .destructive) {
                                settings.favourites.removeAll { $0.id == fav.id }
                            } label: { Label("Remove", systemImage: "trash") }
                        }
                    }
                    Button {
                        ContactPicker.shared.pick { name, number in
                            call(number, name: name)
                        }
                    } label: {
                        Label("Contacts", systemImage: "person.crop.circle")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Color.white.opacity(0.35), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .foregroundStyle(.primary)
                    if settings.favourites.isEmpty {
                        Text("Tap + to add people. Press and hold one to remove it.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard()
    }

    // MARK: Recents

    private var recents: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recents").font(.title2.weight(.bold))
            if settings.recents.isEmpty {
                Text("Calls you start from Car Dash show here. iOS doesn't let any app read the Phone app's call history.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(settings.recents) { call in
                            Button {
                                self.call(call.number, name: call.name)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(call.name ?? call.number).font(.headline).lineLimit(1)
                                        if call.name != nil {
                                            Text(call.number).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    Text(call.date.formatted(.relative(presentation: .named)))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard()
    }

    // MARK: Keypad

    private let keys: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["*", "0", "#"]]

    private var keypad: some View {
        VStack(spacing: 8) {
            HStack {
                Text(number.isEmpty ? " " : number)
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .truncationMode(.head)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                Button {
                    if !number.isEmpty { number.removeLast() }
                } label: {
                    Image(systemName: "delete.left.fill")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .foregroundStyle(.secondary)
                .opacity(number.isEmpty ? 0 : 1)
                .onLongPressGesture { number = "" }
            }
            .frame(height: 44)

            ForEach(keys, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        Text(key)
                            .font(.system(size: 26, weight: .semibold, design: .rounded))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.white.opacity(0.4), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contentShape(Rectangle())
                            .onTapGesture { number.append(key) }
                            .onLongPressGesture(minimumDuration: 0.5) {
                                if key == "0" { number.append("+") }
                            }
                            .accessibilityAddTraits(.isButton)
                    }
                }
            }

            Button {
                call(number, name: nil)
            } label: {
                Label("Call", systemImage: "phone.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color.callGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .disabled(number.isEmpty)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .layoutPriority(1)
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
