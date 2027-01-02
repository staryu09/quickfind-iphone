import SwiftUI
import UserNotifications

@main
struct StepOnApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if Demo.screen != nil {
                Demo.view
                    .environment(Demo.store)
                    .environment(Demo.diary)
                    .environment(delegate.link)
                    .tint(Theme.accent)
            } else {
                root
            }
            #else
            root
            #endif
        }
    }

    private var root: some View {
        RootView()
            .environment(delegate.store)
            .environment(delegate.diary)
            .environment(delegate.link)
            .tint(Theme.accent)
    }
}

/// Owns everything that has to work when iOS starts the app in the background with no screen.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let store = ReadingStore()
    let diary = DiaryStore()
    let link = ScaleLink()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        link.onWeight = { [store] kg in Notices.weighed(store.add(kg: kg)) }
        link.start()
        Notices.scheduleExpiry()
        return true
    }

    // With the app on screen the number is already in front of you, so stay quiet.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done(notification.request.identifier == Notices.expiryID ? [.banner] : [])
    }
}

enum Theme {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.42, green: 0.80, blue: 0.74, alpha: 1)
            : UIColor(red: 0.04, green: 0.42, blue: 0.40, alpha: 1)
    })
}

extension Theme {
    /// Text on an accent button: white in light mode, black on the paler accent in dark mode.
    static let onAccent = Color(uiColor: .systemBackground)
}

/// "82.4", always one decimal, the way the scale shows it.
func kilos(_ kg: Double) -> String { kg.formatted(.number.precision(.fractionLength(1))) }

/// "0.3 kg down", "0.3 kg up" or "no change".
func change(_ kg: Double) -> String {
    if abs(kg) < 0.05 { return "no change" }
    return "\(kilos(abs(kg))) kg \(kg < 0 ? "down" : "up")"
}
