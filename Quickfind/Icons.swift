import UIKit

struct StoreApp {
    let id: Int
    let name: String
    let artwork: URL?
}

/// App icons and app search, both from Apple's public App Store lookup.
/// Icons are kept on the phone after the first download.
@MainActor
final class Icons {
    static let shared = Icons()

    private let memory = NSCache<NSString, UIImage>()
    private let folder: URL
    private var asked = Set<Int>()

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        folder = caches.appendingPathComponent("icons", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func file(_ id: Int) -> URL { folder.appendingPathComponent("\(id).png") }

    /// True once the App Store has confirmed the number belongs to this app.
    func isConfirmed(_ app: AppEntry) -> Bool {
        guard let id = app.storeID else { return false }
        return app.id.hasPrefix("s:") || FileManager.default.fileExists(atPath: file(id).path)
    }

    func icon(for app: AppEntry) -> UIImage {
        if let id = app.storeID {
            let key = String(id) as NSString
            if let hit = memory.object(forKey: key) { return hit }
            if let image = UIImage(contentsOfFile: file(id).path) {
                memory.setObject(image, forKey: key)
                return image
            }
        }
        return letter(app.name)
    }

    /// Fetches any icons that aren't on the phone yet.
    func fetch(_ apps: [AppEntry]) {
        var wanted: [Int: AppEntry] = [:]
        for app in apps {
            if let id = app.storeID, !asked.contains(id),
               !FileManager.default.fileExists(atPath: file(id).path) { wanted[id] = app }
        }
        if wanted.isEmpty { return }
        asked.formUnion(wanted.keys)
        let ids = wanted.keys.map { String($0) }.joined(separator: ",")
        let query = [URLQueryItem(name: "id", value: ids), URLQueryItem(name: "limit", value: "200")]
        request("lookup", query) { [weak self] found in
            guard let self = self else { return }
            guard let found = found else { // offline: allow another go next time
                self.asked.subtract(wanted.keys)
                return
            }
            for result in found {
                guard let app = wanted[result.id], let art = result.artwork else { continue }
                let same = !Set(Text.words(app.name)).isDisjoint(with: Text.words(result.name))
                if same || app.id.hasPrefix("s:") { self.download(art, id: result.id) }
            }
        }
    }

    func searchStore(_ text: String, done: @escaping @MainActor ([StoreApp]?) -> Void) {
        let query = [URLQueryItem(name: "term", value: text), URLQueryItem(name: "entity", value: "software"),
                     URLQueryItem(name: "limit", value: "15")]
        request("search", query, done: done)
    }

    private func download(_ url: URL, id: Int) {
        let target = file(id)
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data, UIImage(data: data) != nil else { return }
            try? data.write(to: target, options: .atomic)
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .iconsChanged, object: nil)
            }
        }.resume()
    }

    private func request(_ path: String, _ query: [URLQueryItem],
                         done: @escaping @MainActor ([StoreApp]?) -> Void) {
        var c = URLComponents()
        c.scheme = "https"
        c.host = "itunes.apple.com"
        c.path = "/" + path
        let country = Locale.current.region?.identifier ?? "AU"
        c.queryItems = query + [URLQueryItem(name: "country", value: country)]
        guard let url = c.url else { done(nil); return }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            var list: [StoreApp]?
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let results = json["results"] as? [[String: Any]] {
                list = results.compactMap { r in
                    guard let id = r["trackId"] as? Int, let name = r["trackName"] as? String else { return nil }
                    return StoreApp(id: id, name: name, artwork: (r["artworkUrl100"] as? String).flatMap { URL(string: $0) })
                }
            }
            let result = list
            DispatchQueue.main.async { done(result) }
        }.resume()
    }

    /// Stand-in tile with the app's first letter.
    private func letter(_ name: String) -> UIImage {
        let key = "letter:" + name as NSString
        if let hit = memory.object(forKey: key) { return hit }
        let size = CGSize(width: 36, height: 36)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            Look.tile.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let text = String(name.prefix(1)).uppercased() as NSString
            let style: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 19, weight: .medium),
                .foregroundColor: UIColor.white,
            ]
            let box = text.size(withAttributes: style)
            text.draw(at: CGPoint(x: (size.width - box.width) / 2, y: (size.height - box.height) / 2),
                      withAttributes: style)
        }
        memory.setObject(image, forKey: key)
        return image
    }
}
