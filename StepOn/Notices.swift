import Foundation
import UserNotifications

enum Notices {
    static let expiryID = "expiry"

    static func askPermission() {
        #if DEBUG
        if Demo.screen != nil { return }
        #endif
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            scheduleExpiry()
        }
    }

    static func weighed(_ outcome: ReadingStore.Outcome) {
        let content = UNMutableNotificationContent()
        switch outcome {
        case .saved(let reading, let previous):
            content.title = "\(kilos(reading.kg)) kg"
            content.body = previous.map { "Saved, \(change(reading.kg - $0.kg)) since last time" } ?? "Saved"
        case .held(let reading):
            content.title = "Was that you?"
            content.body = "\(kilos(reading.kg)) kg is a long way from your last weight. Open Step On to keep or discard it."
        case .duplicate, .ignored:
            return
        }
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    /// When the signature this copy was installed with runs out. Seven days on a free Apple Account.
    static let expiry: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8)),
              start.lowerBound < end.upperBound,
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }()

    /// Once the signature runs out the app stops silently, so warn a day ahead.
    static func scheduleExpiry() {
        guard let expiry else { return }
        let wait = expiry.addingTimeInterval(-86_400).timeIntervalSinceNow
        guard wait > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Step On stops working tomorrow"
        content.body = "Refresh it with Sideloadly on the PC to keep recording. Your weights stay put."
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: expiryID, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
    }
}
