import Contacts
import MediaPlayer
import UIKit

final class SettingsViewController: UITableViewController {
    private enum Row { case apps, contacts, music, limit, keyboard, clear, button }
    private let groups: [[Row]] = [[.apps, .contacts, .music], [.limit, .keyboard, .clear], [.button]]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Settings"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "row")
    }

    override func numberOfSections(in tableView: UITableView) -> Int { groups.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return groups[section].count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "row", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.secondaryTextProperties.color = .secondaryLabel
        cell.accessoryView = nil
        cell.accessoryType = .none
        cell.selectionStyle = .default
        switch groups[indexPath.section][indexPath.row] {
        case .apps:
            content.text = "Your apps"
            content.secondaryText = "Choose which apps to search"
            cell.accessoryType = .disclosureIndicator
        case .contacts:
            content.text = "Search contacts"
            content.secondaryText = "Opens the contact card"
            cell.selectionStyle = .none
            cell.accessoryView = toggle(Store.contactsOn && Sources.contactsAllowed) { [weak self] on in
                self?.setContacts(on)
            }
        case .music:
            content.text = "Search music"
            content.secondaryText = "Plays artists and albums from your Music library"
            cell.selectionStyle = .none
            cell.accessoryView = toggle(Store.musicOn && Sources.musicAllowed) { [weak self] on in
                self?.setMusic(on)
            }
        case .limit:
            content.text = "Number of items shown"
            content.secondaryText = "Up to \(Store.limit)"
        case .keyboard:
            content.text = "Show keyboard on opening"
            content.secondaryText = "When off, tap the search bar to type"
            cell.selectionStyle = .none
            cell.accessoryView = toggle(Store.keyboardOn) { on in Store.keyboardOn = on }
        case .clear:
            content.text = "Clear usage history"
            content.secondaryText = "Empties the recently used list"
        case .button:
            content.text = "Open with the Action button"
            content.secondaryText = "Start a search from any app"
        }
        cell.contentConfiguration = content
        return cell
    }

    private func toggle(_ on: Bool, _ changed: @escaping @MainActor (Bool) -> Void) -> UISwitch {
        let s = UISwitch()
        s.isOn = on
        s.addAction(UIAction { action in
            if let sender = action.sender as? UISwitch { changed(sender.isOn) }
        }, for: .valueChanged)
        return s
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch groups[indexPath.section][indexPath.row] {
        case .apps:
            navigationController?.pushViewController(AppPickerViewController(style: .insetGrouped), animated: true)
        case .contacts, .music, .keyboard:
            break
        case .limit:
            askLimit()
        case .clear:
            askClear()
        case .button:
            tell("Open with the Action button",
                 "In the iPhone's Settings, tap Action Button, swipe to Shortcut, tap Choose a Shortcut and pick Quickfind, then Search. After that, press and hold the Action button from any app.")
        }
    }

    // MARK: Permissions

    private func setContacts(_ on: Bool) {
        if !on {
            Store.contactsOn = false
            return
        }
        CNContactStore().requestAccess(for: .contacts) { granted, _ in
            DispatchQueue.main.async { [weak self] in
                Store.contactsOn = granted
                self?.settled(granted)
            }
        }
    }

    private func setMusic(_ on: Bool) {
        if !on {
            Store.musicOn = false
            return
        }
        MPMediaLibrary.requestAuthorization { status in
            let granted = status == .authorized
            DispatchQueue.main.async { [weak self] in
                Store.musicOn = granted
                self?.settled(granted)
            }
        }
    }

    private func settled(_ granted: Bool) {
        tableView.reloadData()
        if granted { return }
        let alert = UIAlertController(title: "Allow this in the iPhone's settings for Quickfind",
                                      message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        })
        present(alert, animated: true, completion: nil)
    }

    // MARK: Questions

    private func askLimit() {
        let alert = UIAlertController(title: "Number of items shown", message: "Enter 1 to \(Store.maxLimit)",
                                      preferredStyle: .alert)
        alert.addTextField { box in
            box.text = String(Store.limit)
            box.keyboardType = .numberPad
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            guard let n = Int(alert?.textFields?.first?.text ?? ""), (1...Store.maxLimit).contains(n) else {
                self?.askLimit()
                return
            }
            Store.limit = n
            self?.tableView.reloadData()
        })
        present(alert, animated: true, completion: nil)
    }

    private func askClear() {
        let alert = UIAlertController(title: "Clear usage history?",
                                      message: "The recently used list will be emptied. This can't be undone.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { _ in Store.clearUsage() })
        present(alert, animated: true, completion: nil)
    }
}
