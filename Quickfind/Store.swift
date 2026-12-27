import Foundation

extension Notification.Name {
    static let startSearch = Notification.Name("quickfind.startSearch")
    static let iconsChanged = Notification.Name("quickfind.iconsChanged")
}

/// Everything Quickfind remembers. It all stays on the phone.
enum Store {
    static let defaultLimit = 20
    static let maxLimit = 500
    private static var d: UserDefaults { UserDefaults.standard }

    // MARK: Usage

    static var usage: [String: Double] {
        return d.dictionary(forKey: "usage") as? [String: Double] ?? [:]
    }

    static func opened(_ item: Item) {
        var all = usage
        all[item.key] = Date().timeIntervalSince1970
        d.set(all, forKey: "usage")
    }

    static func forget(_ key: String) {
        var all = usage
        all[key] = nil
        d.set(all, forKey: "usage")
    }

    static func clearUsage() { d.removeObject(forKey: "usage") }

    // MARK: Web links (address -> name)

    static var links: [String: String] {
        return d.dictionary(forKey: "links") as? [String: String] ?? [:]
    }

    static func saveLink(_ address: String, name: String) {
        var all = links
        all[address] = name
        d.set(all, forKey: "links")
    }

    static func removeLink(_ address: String) {
        var all = links
        all[address] = nil
        d.set(all, forKey: "links")
    }

    // MARK: Apps

    /// Starts with Apple's own apps until the list is changed.
    static var apps: [AppEntry] {
        get {
            if let data = d.data(forKey: "apps"),
               let list = try? JSONDecoder().decode([AppEntry].self, from: data) {
                return list
            }
            return Catalogue.apple
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { d.set(data, forKey: "apps") }
        }
    }

    static func app(_ id: String) -> AppEntry? { apps.first { $0.id == id } }

    static func add(_ entry: AppEntry) {
        var list = apps.filter { $0.id != entry.id }
        list.append(entry)
        apps = list
    }

    static func removeApp(_ id: String) {
        apps = apps.filter { $0.id != id }
        forget("\(Kind.app.rawValue):\(id)")
    }

    // MARK: Settings

    static var choseApps: Bool {
        get { d.bool(forKey: "choseApps") }
        set { d.set(newValue, forKey: "choseApps") }
    }
    static var contactsOn: Bool {
        get { d.bool(forKey: "contacts") }
        set { d.set(newValue, forKey: "contacts") }
    }
    static var musicOn: Bool {
        get { d.bool(forKey: "music") }
        set { d.set(newValue, forKey: "music") }
    }
    /// Opens ready to type unless switched off.
    static var keyboardOn: Bool {
        get { d.object(forKey: "keyboard") as? Bool ?? true }
        set { d.set(newValue, forKey: "keyboard") }
    }
    static var limit: Int {
        get { d.object(forKey: "limit") as? Int ?? defaultLimit }
        set { d.set(newValue, forKey: "limit") }
    }
}
