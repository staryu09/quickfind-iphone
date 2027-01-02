import Foundation
import Observation

/// One calendar day, such as 2027-01-02. Stored as text so it never shifts with time zones.
struct DayKey: Hashable, Identifiable {
    let text: String
    var id: String { text }

    init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        text = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func date(calendar: Calendar = .current) -> Date {
        let n = text.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: n[0], month: n[1], day: n[2])) ?? .now
    }
}

struct Food: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    /// What the estimate is made of, such as "Rice 200, chicken curry 350".
    var detail = ""
    var calories: Int?
    var isEstimate = false
}

struct Workout: Codable, Identifiable, Equatable {
    var id = UUID()
    var calories: Int?
    var hasPhoto = false
}

struct Day: Codable, Equatable {
    var comment = ""
    var foods: [Food] = []
    var workouts: [Workout] = []

    var isEmpty: Bool { foods.isEmpty && workouts.isEmpty && comment.isEmpty }
    var eaten: Int { foods.compactMap(\.calories).reduce(0, +) }
    var burnt: Int { workouts.compactMap(\.calories).reduce(0, +) }
    var uncounted: Int { foods.filter { $0.calories == nil }.count }
}

@Observable
final class DiaryStore {
    private(set) var days: [String: Day] = [:]
    /// Photos being looked at right now.
    var estimating: Set<UUID> = []

    @ObservationIgnored private let file: URL
    @ObservationIgnored private let photos: URL

    init(folder: URL = .applicationSupportDirectory) {
        file = folder.appending(path: "diary.json")
        photos = folder.appending(path: "diary-photos")
        try? FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            days = try JSONDecoder().decode([String: Day].self, from: data)
        } catch {
            // Never write over a file that could not be read.
            let aside = folder.appending(path: "diary-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file, to: aside)
        }
    }

    func day(_ key: DayKey) -> Day { days[key.text] ?? Day() }

    func photo(_ id: UUID) -> URL { photos.appending(path: "\(id.uuidString).jpg") }

    func setComment(_ text: String, on key: DayKey) {
        change(key) { $0.comment = text }
    }

    /// Adds the food, or replaces the one with the same id.
    func save(_ food: Food, on key: DayKey) {
        change(key) { day in
            if let i = day.foods.firstIndex(where: { $0.id == food.id }) { day.foods[i] = food } else { day.foods.append(food) }
        }
    }

    func save(_ workout: Workout, on key: DayKey) {
        change(key) { day in
            if let i = day.workouts.firstIndex(where: { $0.id == workout.id }) { day.workouts[i] = workout } else { day.workouts.append(workout) }
        }
    }

    func delete(_ food: Food, on key: DayKey) {
        change(key) { $0.foods.removeAll { $0.id == food.id } }
        try? FileManager.default.removeItem(at: photo(food.id))
    }

    func delete(_ workout: Workout, on key: DayKey) {
        change(key) { $0.workouts.removeAll { $0.id == workout.id } }
        try? FileManager.default.removeItem(at: photo(workout.id))
    }

    /// Fills in an estimate, unless the food was deleted or given a number while it was being worked out.
    func fill(_ id: UUID, name: String, detail: String, calories: Int, on key: DayKey) {
        change(key) { day in
            guard let i = day.foods.firstIndex(where: { $0.id == id }), day.foods[i].calories == nil else { return }
            if day.foods[i].name.isEmpty { day.foods[i].name = name }
            day.foods[i].detail = detail
            day.foods[i].calories = calories
            day.foods[i].isEstimate = true
        }
    }

    private func change(_ key: DayKey, _ edit: (inout Day) -> Void) {
        var day = self.day(key)
        edit(&day)
        days[key.text] = day.isEmpty ? nil : day
        if let data = try? JSONEncoder().encode(days) { try? data.write(to: file, options: .atomic) }
    }
}

enum MonthGrid {
    /// The days of a month in rows of seven, with nil for the blanks before the 1st.
    static func days(of month: Date, calendar: Calendar = .current) -> [Date?] {
        guard let span = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let blanks = (calendar.component(.weekday, from: span.start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: blanks)
            + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: span.start) }
    }
}
