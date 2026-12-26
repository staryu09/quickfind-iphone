import UIKit

/// Tick the apps to search. Typing also looks in the App Store for anything not listed.
final class AppPickerViewController: UITableViewController, UISearchResultsUpdating {
    private struct Section {
        let title: String
        let note: String?
        let apps: [AppEntry]
    }

    private var sections: [Section] = []
    private var found: [AppEntry] = []
    private var query = ""
    private var pending: DispatchWorkItem?
    private var observer: NSObjectProtocol?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Your apps"
        table.register(UITableViewCell.self, forCellReuseIdentifier: "app")
        let search = UISearchController(searchResultsController: nil)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.placeholder = "Search the list or the App Store"
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        })
        observer = NotificationCenter.default.addObserver(forName: .iconsChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.table.reloadData() }
        }
        Icons.shared.fetch(Catalogue.all + Store.apps)
        rebuild()
    }

    private var table: UITableView { tableView }

    private func rebuild() {
        let known = Set(Catalogue.all.map { $0.id })
        let mine = Store.apps.filter { !known.contains($0.id) }
        func matching(_ list: [AppEntry]) -> [AppEntry] {
            if query.isEmpty { return list }
            return list.filter { Ranker.match(Text.normalise($0.name), query) < 9 }
        }
        let listed = Set(Catalogue.all.compactMap { $0.storeID } + mine.compactMap { $0.storeID })
        let store = query.isEmpty ? [] : found.filter { !listed.contains($0.storeID ?? 0) }
        sections = [
            Section(title: "Popular apps", note: query.isEmpty
                ? "Tick the ones on this iPhone. Search above to add any other app from the App Store." : nil,
                    apps: matching(Catalogue.others)),
            Section(title: "Added by you", note: nil, apps: matching(mine)),
            Section(title: "Apple apps", note: nil, apps: matching(Catalogue.apple)),
            Section(title: "From the App Store", note: nil, apps: store),
        ].filter { !$0.apps.isEmpty }
        table.reloadData()
    }

    func updateSearchResults(for searchController: UISearchController) {
        let text = searchController.searchBar.text ?? ""
        let next = Text.normalise(text)
        if next == query { return }
        query = next
        found = []
        rebuild()
        pending?.cancel()
        if next.count < 2 { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.searchStore(text, for: next) }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private func searchStore(_ text: String, for wanted: String) {
        Icons.shared.searchStore(text) { [weak self] list in
            guard let self = self, self.query == wanted, let list = list else { return }
            self.found = list.map {
                AppEntry(id: "s:\($0.id)", name: Text.shortAppName($0.name), storeID: $0.id, opens: [])
            }
            Icons.shared.fetch(self.found)
            self.rebuild()
        }
    }

    // MARK: List

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].apps.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sections[section].title
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return sections[section].note
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "app", for: indexPath)
        let app = sections[indexPath.section].apps[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = app.name
        content.image = Icons.shared.icon(for: app)
        content.imageProperties.maximumSize = CGSize(width: 30, height: 30)
        content.imageProperties.cornerRadius = 7
        cell.contentConfiguration = content
        cell.accessoryType = Store.app(app.id) == nil ? .none : .checkmark
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let app = sections[indexPath.section].apps[indexPath.row]
        if Store.app(app.id) != nil {
            Store.removeApp(app.id)
        } else {
            Store.add(app)
            if app.opens.isEmpty {
                (navigationItem.searchController ?? self).tell(
                    "\(app.name) added",
                    "Quickfind doesn't know this app's link, so it opens the App Store page and you tap Open there. To go straight to the app, press and hold it in your search results and choose Change how it opens.")
            }
        }
        rebuild()
    }
}
