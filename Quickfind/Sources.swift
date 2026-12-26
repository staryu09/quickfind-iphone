import Contacts
import Foundation
import MediaPlayer

/// Collects everything that can be searched. Call `load` off the main thread.
enum Sources {
    static func quick() -> [Item] {
        let apps = Store.apps.map { Item(kind: .app, id: $0.id, title: $0.name) }
        let links = Store.links.map { Item(kind: .link, id: $0.key, title: $0.value, subtitle: $0.key) }
        return apps + links
    }

    static func load() -> [Item] {
        var items = quick()
        if Store.contactsOn { items += contacts() }
        if Store.musicOn { items += music() }
        return items
    }

    static var contactsAllowed: Bool {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .notDetermined, .denied, .restricted: return false
        default: return true // full access, or only the contacts picked on iOS 18 and later
        }
    }

    static var musicAllowed: Bool { MPMediaLibrary.authorizationStatus() == .authorized }

    private static func contacts() -> [Item] {
        guard contactsAllowed else { return [] }
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactOrganizationNameKey as NSString,
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var out: [Item] = []
        try? CNContactStore().enumerateContacts(with: request) { contact, _ in
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? contact.organizationName
            if !name.isEmpty {
                out.append(Item(kind: .contact, id: contact.identifier, title: name, subtitle: "Contact"))
            }
        }
        return out
    }

    private static func music() -> [Item] {
        guard musicAllowed else { return [] }
        var out: [Item] = []
        for group in MPMediaQuery.artists().collections ?? [] {
            if let song = group.representativeItem, let name = song.artist, !name.isEmpty {
                out.append(Item(kind: .artist, id: String(song.artistPersistentID), title: name, subtitle: "Artist"))
            }
        }
        for group in MPMediaQuery.albums().collections ?? [] {
            if let song = group.representativeItem, let name = song.albumTitle, !name.isEmpty {
                let by = song.albumArtist ?? song.artist ?? ""
                out.append(Item(kind: .album, id: String(song.albumPersistentID), title: name,
                                subtitle: by.isEmpty ? "Album" : by))
            }
        }
        return out
    }
}
