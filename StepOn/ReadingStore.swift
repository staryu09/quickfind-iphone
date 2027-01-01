import Foundation
import Observation

struct Reading: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kg: Double
    /// Set aside because it was too far from the last weight to be the same person.
    var held = false
}

@Observable
final class ReadingStore {
    enum Outcome: Equatable {
        case saved(Reading, previous: Reading?)
        case held(Reading)
        case duplicate
    }

    /// Oldest first.
    private(set) var all: [Reading] = []

    /// A weight further than this from the last one is set aside instead of saved.
    var limit: Double {
        didSet { UserDefaults.standard.set(limit, forKey: "limit") }
    }

    @ObservationIgnored private let file: URL

    init(folder: URL = .applicationSupportDirectory) {
        let saved = UserDefaults.standard.double(forKey: "limit")
        limit = saved > 0 ? saved : 5
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appending(path: "readings.json")
        guard let data = try? Data(contentsOf: file) else { return }
        do {
            all = try JSONDecoder().decode([Reading].self, from: data)
        } catch {
            // Never write over a file that could not be read.
            let aside = folder.appending(path: "readings-unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: file, to: aside)
        }
    }

    var mine: [Reading] { all.filter { !$0.held } }
    var waiting: [Reading] { all.filter(\.held) }

    func add(kg: Double, at date: Date = .now) -> Outcome {
        // The scale can reconnect before it sleeps and repeat the weight it just sent.
        if let last = all.last, abs(last.kg - kg) < 0.001, date.timeIntervalSince(last.date) < 120 {
            return .duplicate
        }
        let previous = mine.last
        var reading = Reading(date: date, kg: kg)
        if let previous, abs(previous.kg - kg) > limit { reading.held = true }
        all.append(reading)
        save()
        return reading.held ? .held(reading) : .saved(reading, previous: previous)
    }

    func accept(_ reading: Reading) {
        guard let i = all.firstIndex(where: { $0.id == reading.id }) else { return }
        all[i].held = false
        save()
    }

    func delete(_ reading: Reading) {
        all.removeAll { $0.id == reading.id }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(all) else { return }
        #if os(iOS)
        // Readable while the phone is locked, which is when most weigh-ins will arrive.
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try? data.write(to: file, options: .atomic)
        #endif
    }

    // MARK: Trend

    /// For each weigh-in, the average of the seven days up to it.
    var trend: [Reading] {
        let list = mine
        var start = 0
        return list.indices.map { i in
            while list[i].date.timeIntervalSince(list[start].date) > 7 * 86_400 { start += 1 }
            let window = list[start...i]
            let mean = window.map(\.kg).reduce(0, +) / Double(window.count)
            return Reading(id: list[i].id, date: list[i].date, kg: mean)
        }
    }

    /// How the seven-day average has moved over about a month, once there is a month to compare.
    var monthChange: Double? {
        let t = trend
        guard let last = t.last,
              let then = t.last(where: { last.date.timeIntervalSince($0.date) >= 28 * 86_400 }),
              last.date.timeIntervalSince(then.date) <= 45 * 86_400
        else { return nil }
        return last.kg - then.kg
    }

    var csv: String {
        let f = ISO8601DateFormatter()
        f.timeZone = .current
        return "date,weight_kg\n" + mine.map { "\(f.string(from: $0.date)),\(String(format: "%.2f", $0.kg))\n" }.joined()
    }
}
