import Foundation

/// What a search result is. The order is also the tie-break order in results.
enum Kind: Int {
    case app = 0, link, contact, artist, album
}

struct Item {
    let kind: Kind
    let id: String
    let title: String
    let subtitle: String
    let norm: String

    init(kind: Kind, id: String, title: String, subtitle: String = "") {
        self.kind = kind
        self.id = id
        self.title = Text.clean(title)
        self.subtitle = Text.clean(subtitle)
        self.norm = Text.normalise(self.title)
    }

    var key: String { "\(kind.rawValue):\(id)" }
}

enum Text {
    static func clean(_ s: String) -> String {
        let parts = s.components(separatedBy: CharacterSet(charactersIn: "\t\r\n"))
        return parts.filter { !$0.isEmpty }.joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Lower case with accents removed, so "cafe" finds "Café".
    static func normalise(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.decomposedStringWithCanonicalMapping.unicodeScalars
        where u.properties.generalCategory != .nonspacingMark {
            out.append(u)
        }
        return String(out).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func words(_ s: String) -> [String] {
        return normalise(s).split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
    }

    /// "TradingView: Track All Markets" -> "TradingView"
    static func shortAppName(_ s: String) -> String {
        var name = s
        for mark in [": ", " - ", " – ", " — ", " | "] {
            if let r = name.range(of: mark) { name = String(name[..<r.lowerBound]) }
        }
        name = clean(name)
        return name.isEmpty ? clean(s) : name
    }
}

/// The same ranking as the Android app: how well the name matches comes first,
/// then the most recently opened, then names that start with the search.
enum Ranker {
    private static let noMatch = 9

    static func search(_ items: [Item], _ text: String, usage: [String: Double], limit: Int) -> [Item] {
        let query = Text.normalise(text)
        var hits: [(item: Item, tier: Int, used: Double, starts: Bool)] = []
        for item in items {
            let tier = match(item.norm, query)
            if tier == noMatch { continue }
            let used = usage[item.key]
            if query.isEmpty && used == nil { continue }
            hits.append((item, tier, used ?? 0, item.norm.hasPrefix(query)))
        }
        hits.sort { a, b in
            if a.tier != b.tier { return a.tier < b.tier }
            if a.used != b.used { return a.used > b.used }
            if a.starts != b.starts { return a.starts }
            if a.item.kind != b.item.kind { return a.item.kind.rawValue < b.item.kind.rawValue }
            return a.item.norm < b.item.norm
        }
        return hits.prefix(limit).map { $0.item }
    }

    /// 0 exact, 1 every word starts a word in the name, 2 initials, 3 anywhere, 9 none.
    static func match(_ name: String, _ query: String) -> Int {
        if query.isEmpty { return 1 }
        if name == query { return 0 }
        let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if words.allSatisfy({ startsWord(name, $0) }) { return 1 }
        if query.count > 1 && initials(name).hasPrefix(query) { return 2 }
        return name.contains(query) ? 3 : noMatch
    }

    static func startsWord(_ name: String, _ word: String) -> Bool {
        var from = name.startIndex
        while let r = name.range(of: word, range: from..<name.endIndex) {
            if r.lowerBound == name.startIndex { return true }
            let before = name[name.index(before: r.lowerBound)]
            if !(before.isLetter || before.isNumber) { return true }
            from = name.index(after: r.lowerBound)
        }
        return false
    }

    static func initials(_ name: String) -> String {
        return String(Text.words(name).compactMap { $0.first })
    }
}

enum WebAddress {
    /// Adds https:// when missing. Returns nil if it isn't a web address.
    static func tidy(_ s: String) -> String? {
        var text = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text.contains(" ") { return nil }
        let lower = text.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            if text.contains("://") { return nil }
            text = "https://" + text
        }
        guard let host = URL(string: text)?.host, host.contains("."), !host.hasSuffix(".") else { return nil }
        return text
    }

    static func siteName(_ address: String) -> String {
        let host = URL(string: address)?.host ?? address
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

/// An app Quickfind can open. `opens` is tried in order. Each entry is either a
/// link such as "spotify://" or the name of a shortcut in the Shortcuts app.
struct AppEntry: Codable {
    var id: String
    var name: String
    var storeID: Int?
    var opens: [String]

    static func isLink(_ s: String) -> Bool { s.contains(":") }

    static func url(for target: String) -> URL? {
        if isLink(target) { return URL(string: target) }
        var c = URLComponents()
        c.scheme = "shortcuts"
        c.host = "run-shortcut"
        c.queryItems = [URLQueryItem(name: "name", value: target)]
        return c.url
    }
}
