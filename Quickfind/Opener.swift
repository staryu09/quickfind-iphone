import MediaPlayer
import UIKit

/// Opens apps, links and music. Contacts are shown inside Quickfind instead.
@MainActor
enum Opener {
    static func open(_ item: Item, done: @escaping @MainActor (Bool) -> Void) {
        switch item.kind {
        case .app:
            guard let app = Store.app(item.id) else { done(false); return }
            var urls: [URL] = app.opens.compactMap { AppEntry.url(for: $0) }
            if let page = storePage(app) { urls.append(page) }
            tryEach(urls[...], done: done)
        case .link:
            guard let url = URL(string: item.id) else { done(false); return }
            tryEach([url], done: done)
        case .artist, .album:
            play(item, done: done)
        case .contact:
            done(false)
        }
    }

    /// Works through the links until one opens.
    private static func tryEach(_ urls: ArraySlice<URL>, done: @escaping @MainActor (Bool) -> Void) {
        guard let url = urls.first else { done(false); return }
        UIApplication.shared.open(url, options: [:]) { opened in
            if opened { done(true) } else { tryEach(urls.dropFirst(), done: done) }
        }
    }

    /// The App Store page has an Open button when the app is installed, so it is the last resort.
    static func storePage(_ app: AppEntry) -> URL? {
        if let id = app.storeID, Icons.shared.isConfirmed(app) {
            return URL(string: "itms-apps://apps.apple.com/app/id\(id)")
        }
        var c = URLComponents(string: "itms-apps://search.itunes.apple.com/WebObjects/MZSearch.woa/wa/search")
        c?.queryItems = [URLQueryItem(name: "media", value: "software"), URLQueryItem(name: "term", value: app.name)]
        return c?.url
    }

    private static func play(_ item: Item, done: @escaping @MainActor (Bool) -> Void) {
        guard let id = UInt64(item.id) else { done(false); return }
        let isArtist = item.kind == .artist
        let query = isArtist ? MPMediaQuery.artists() : MPMediaQuery.albums()
        let property = isArtist ? MPMediaItemPropertyArtistPersistentID : MPMediaItemPropertyAlbumPersistentID
        query.addFilterPredicate(MPMediaPropertyPredicate(value: NSNumber(value: id), forProperty: property))
        guard let songs = query.items, !songs.isEmpty else { done(false); return }
        let player = MPMusicPlayerController.systemMusicPlayer
        player.setQueue(with: query)
        player.play()
        if let url = URL(string: "music://") { tryEach([url], done: done) } else { done(true) }
    }
}
