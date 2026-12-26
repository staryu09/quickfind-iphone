import AppIntents
import Foundation

/// Lets the Action button, Siri and the Shortcuts app start a search.
struct SearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Search"
    static let description = IntentDescription("Opens Quickfind ready to type.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .startSearch, object: nil)
        return .result()
    }
}

struct QuickfindShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SearchIntent(),
            phrases: ["Search with \(.applicationName)", "Open \(.applicationName) search"],
            shortTitle: "Search",
            systemImageName: "magnifyingglass"
        )
    }
}
