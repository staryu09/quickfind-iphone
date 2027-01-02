import Foundation

enum Wedding {
    private static let day = DateComponents(year: 2027, month: 3, day: 13)

    static var date: Date { Calendar(identifier: .gregorian).date(from: day)! }

    /// Whole calendar days to go: 1 on the day before, 0 on the day, nil afterwards.
    static func daysToGo(from now: Date = .now) -> Int? {
        let calendar = Calendar(identifier: .gregorian)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? -1
        return days >= 0 ? days : nil
    }
}
