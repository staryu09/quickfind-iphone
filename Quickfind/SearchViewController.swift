import Contacts
import ContactsUI
import UIKit

final class SearchViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate {
    private let logo = UIImageView()
    private let name = UILabel()
    private let field = UITextField()
    private let clear = UIButton(type: .system)
    private let more = UIButton(type: .system)
    private let table = UITableView(frame: .zero, style: .plain)
    private let empty = UILabel()
    private var items: [Item] = Sources.quick()
    private var results: [Item] = []
    private var loadCount = 0
    private var observers: [NSObjectProtocol] = []

    // MARK: Screen

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        buildTitleBar()
        buildSearchBar()
        buildList()
        layOut()
        listen()
        refresh()
    }

    private func buildTitleBar() {
        logo.image = Look.logo(30)
        logo.contentMode = .scaleAspectFit
        name.text = "Quickfind"
        name.font = UIFont.systemFont(ofSize: 20)
        name.textColor = .white
    }

    private func buildSearchBar() {
        field.font = UIFont.systemFont(ofSize: 22)
        field.textColor = .white
        field.tintColor = Look.line
        field.attributedPlaceholder = NSAttributedString(
            string: "Find an app", attributes: [.foregroundColor: Look.hint])
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.returnKeyType = .go
        field.enablesReturnKeyAutomatically = false
        field.delegate = self
        field.addAction(UIAction { [weak self] _ in self?.refresh() }, for: .editingChanged)

        clear.setImage(UIImage(systemName: "xmark"), for: .normal)
        clear.tintColor = Look.faint
        clear.accessibilityLabel = "Clear search"
        clear.addAction(UIAction { [weak self] _ in
            self?.field.text = ""
            self?.refresh()
        }, for: .touchUpInside)

        more.setImage(UIImage(systemName: "ellipsis"), for: .normal)
        more.transform = CGAffineTransform(rotationAngle: .pi / 2)
        more.tintColor = Look.faint
        more.accessibilityLabel = "More options"
        more.showsMenuAsPrimaryAction = true
        more.menu = UIMenu(title: "", children: [
            UIAction(title: "Your apps", image: UIImage(systemName: "square.grid.2x2")) { [weak self] _ in
                self?.showPicker()
            },
            UIAction(title: "Add web link", image: UIImage(systemName: "link")) { [weak self] _ in
                self?.askForLink()
            },
            UIAction(title: "Settings", image: UIImage(systemName: "gearshape")) { [weak self] _ in
                self?.show(SettingsViewController(style: .insetGrouped))
            },
        ])
    }

    private func buildList() {
        table.backgroundColor = .black
        table.separatorStyle = .none
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 55
        table.keyboardDismissMode = .onDrag
        table.register(ResultCell.self, forCellReuseIdentifier: ResultCell.reuse)
        table.dataSource = self
        table.delegate = self
        empty.textColor = Look.faint
        empty.font = UIFont.preferredFont(forTextStyle: .subheadline)
        empty.textAlignment = .center
        empty.numberOfLines = 0
    }

    private func layOut() {
        let line = UIView()
        line.backgroundColor = Look.line
        for v in [logo, name, more, field, clear, line, table, empty] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            logo.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            logo.centerYAnchor.constraint(equalTo: more.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 30),
            logo.heightAnchor.constraint(equalToConstant: 30),
            name.leadingAnchor.constraint(equalTo: logo.trailingAnchor, constant: 12),
            name.centerYAnchor.constraint(equalTo: more.centerYAnchor),
            name.trailingAnchor.constraint(equalTo: more.leadingAnchor),
            more.topAnchor.constraint(equalTo: safe.topAnchor, constant: 2),
            more.widthAnchor.constraint(equalToConstant: 48),
            more.heightAnchor.constraint(equalToConstant: 48),
            more.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            field.topAnchor.constraint(equalTo: safe.topAnchor, constant: 52),
            field.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            field.heightAnchor.constraint(equalToConstant: 60),
            field.trailingAnchor.constraint(equalTo: clear.leadingAnchor),
            clear.centerYAnchor.constraint(equalTo: field.centerYAnchor),
            clear.widthAnchor.constraint(equalToConstant: 48),
            clear.heightAnchor.constraint(equalToConstant: 48),
            clear.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            line.topAnchor.constraint(equalTo: field.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            line.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            line.heightAnchor.constraint(equalToConstant: 2),
            table.topAnchor.constraint(equalTo: line.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            empty.topAnchor.constraint(equalTo: line.bottomAnchor, constant: 40),
            empty.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 32),
            empty.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -32),
        ])
    }

    private func listen() {
        on(UIApplication.didEnterBackgroundNotification) { me in
            me.field.text = ""
            me.refresh()
            if !Store.keyboardOn { me.view.endEditing(true) }
        }
        on(UIApplication.didBecomeActiveNotification) { me in
            me.reload()
            me.focus()
        }
        on(.startSearch) { me in
            me.dismiss(animated: false, completion: nil)
            me.navigationController?.popToRootViewController(animated: false)
            me.field.text = ""
            me.refresh()
            me.focus()
        }
        on(.iconsChanged) { me in me.table.reloadData() }
    }

    private func on(_ name: Notification.Name, _ act: @escaping @MainActor (SearchViewController) -> Void) {
        let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let me = self { act(me) }
            }
        }
        observers.append(token)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !Store.choseApps {
            Store.choseApps = true
            showPicker()
        } else {
            focus()
        }
    }

    private func focus() {
        if Store.keyboardOn && navigationController?.topViewController === self && presentedViewController == nil {
            field.becomeFirstResponder()
        }
    }

    // MARK: Searching

    /// Apps and links are ready at once. Contacts and music follow a moment later.
    private func reload() {
        loadCount += 1
        let mine = loadCount
        Icons.shared.fetch(Store.apps)
        DispatchQueue.global(qos: .userInitiated).async {
            let found = Sources.load()
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.loadCount == mine else { return }
                self.items = found
                self.refresh(keepPlace: true)
            }
        }
    }

    private func refresh(keepPlace: Bool = false) {
        let text = field.text ?? ""
        results = Ranker.search(items, text, usage: Store.usage, limit: Store.limit)
        clear.isHidden = text.isEmpty
        let blank = text.trimmingCharacters(in: .whitespaces).isEmpty
        empty.text = blank ? "Apps you open from here will be listed" : "No matches"
        empty.isHidden = !results.isEmpty
        table.reloadData()
        if !keepPlace && !results.isEmpty {
            table.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: false)
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if let first = results.first { open(first) }
        return false
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { results.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: ResultCell.reuse, for: indexPath)
        if let row = cell as? ResultCell, indexPath.row < results.count { row.show(results[indexPath.row]) }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < results.count { open(results[indexPath.row]) }
    }

    // MARK: Opening

    private func open(_ item: Item) {
        if item.kind == .contact {
            openContact(item)
            return
        }
        Opener.open(item) { [weak self] ok in
            if ok {
                Store.opened(item)
                self?.refresh()
            } else {
                self?.tell("Couldn't open \(item.title)")
            }
        }
    }

    private func openContact(_ item: Item) {
        let keys = [CNContactViewController.descriptorForRequiredKeys()]
        guard let contact = try? CNContactStore().unifiedContact(withIdentifier: item.id, keysToFetch: keys) else {
            tell("Couldn't open \(item.title)")
            return
        }
        Store.opened(item)
        let card = CNContactViewController(for: contact)
        card.allowsEditing = false
        show(card)
    }

    private func show(_ screen: UIViewController) {
        view.endEditing(true)
        navigationController?.setNavigationBarHidden(false, animated: true)
        navigationController?.pushViewController(screen, animated: true)
    }

    private func showPicker() { show(AppPickerViewController(style: .insetGrouped)) }

    // MARK: Press and hold

    func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
        guard indexPath.row < results.count else { return nil }
        let item = results[indexPath.row]
        var actions: [UIAction] = []
        if Store.usage[item.key] != nil {
            actions.append(UIAction(title: "Remove from recent list", image: UIImage(systemName: "clock.badge.xmark")) { [weak self] _ in
                Store.forget(item.key)
                self?.refresh(keepPlace: true)
            })
        }
        if item.kind == .app, let app = Store.app(item.id) {
            actions.append(UIAction(title: "Change how it opens", image: UIImage(systemName: "arrow.up.forward.app")) { [weak self] _ in
                self?.askHowToOpen(app)
            })
            actions.append(UIAction(title: "App Store page", image: UIImage(systemName: "info.circle")) { _ in
                if let page = Opener.storePage(app) {
                    UIApplication.shared.open(page, options: [:], completionHandler: nil)
                }
            })
            actions.append(UIAction(title: "Remove from Quickfind", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                Store.removeApp(app.id)
                self?.reload()
            })
        }
        if item.kind == .link {
            actions.append(UIAction(title: "Remove link", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                Store.removeLink(item.id)
                Store.forget(item.key)
                self?.reload()
            })
        }
        if actions.isEmpty { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(title: item.title, children: actions)
        }
    }

    private func askHowToOpen(_ app: AppEntry) {
        let alert = UIAlertController(
            title: app.name,
            message: "Type the app's link, such as spotify://, or the name of a shortcut that opens it. Leave it empty to go back to the standard way.",
            preferredStyle: .alert)
        alert.addTextField { box in
            box.text = app.opens.first
            box.placeholder = "Link or shortcut name"
            box.autocorrectionType = .no
            box.autocapitalizationType = .none
            box.clearButtonMode = .always
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            let text = Text.clean(alert?.textFields?.first?.text ?? "")
            var changed = app
            if text.isEmpty {
                changed.opens = Catalogue.all.first { $0.id == app.id }?.opens ?? []
            } else {
                changed.opens = [text]
            }
            Store.add(changed)
            self?.reload()
        })
        present(alert, animated: true, completion: nil)
    }

    private func askForLink(address: String = "", name: String = "", problem: String? = nil) {
        let alert = UIAlertController(title: "Add web link", message: problem, preferredStyle: .alert)
        alert.addTextField { box in
            box.text = address
            box.placeholder = "Web address"
            box.keyboardType = .URL
            box.autocorrectionType = .no
            box.autocapitalizationType = .none
        }
        alert.addTextField { box in
            box.text = name
            box.placeholder = "Name"
            box.autocapitalizationType = .words
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            let typed = alert?.textFields?.first?.text ?? ""
            let label = Text.clean(alert?.textFields?.last?.text ?? "")
            guard let tidy = WebAddress.tidy(typed) else {
                self?.askForLink(address: typed, name: label, problem: "Enter a web address")
                return
            }
            Store.saveLink(tidy, name: label.isEmpty ? WebAddress.siteName(tidy) : label)
            self?.reload()
        })
        present(alert, animated: true, completion: nil)
    }
}
