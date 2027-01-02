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
        /// Above the maximum, so it belongs to someone else. Nothing is kept.
        case ignored
    }

    /// Oldest first.
    private(set) var all: [Reading] = []

    /// A weight further than this from the last one is set aside instead of saved.
    var limit: Double {
        didSet { UserDefaults.standard.set(limit, forKey: "limit") }
    }

    /// Weights above this belong to someone else and are never saved or shown.
    var maximum: Double {
        didSet { UserDefaults.standard.set(maximum, forKey: "maximum") }
    }

    @ObservationIgnored private let file: URL

    init(folder: URL = .applicationSupportDirectory) {
        let saved = UserDefaults.standard.double(forKey: "limit")
        limit = saved > 0 ? saved : 5
        let top = UserDefaults.standard.double(forKey: "maximum")
        maximum = top > 0 ? top : 71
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

    var mine: [Reading] { all.filter { !$0.held && counts($0.kg) } }
    var waiting: [Reading] { all.filter { $0.held && counts($0.kg) } }

    /// Compared to one decimal, so a weight shown as the maximum still counts.
    func counts(_ kg: Double) -> Bool { (kg * 10).rounded() <= (maximum * 10).rounded() }

    func add(kg: Double, at date: Date = .now) -> Outcome {
        guard counts(kg) else { return .ignored }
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

    /// Kilograms lost over about this many days, or since the first weigh-in when `days` is nil.
    /// Negative means gained. Nil until there is a weigh-in close enough to that long ago.
    func lost(days: Double?) -> Double? {
        let list = mine
        guard let last = list.last, list.count > 1 else { return nil }
        guard let days else { return list[0].kg - last.kg }
        let target = last.date.addingTimeInterval(-days * 86_400)
        func gap(_ r: Reading) -> Double { abs(r.date.timeIntervalSince(target)) / 86_400 }
        guard let then = list.dropLast().min(by: { gap($0) < gap($1) }) else { return nil }
        // Two days either side of a week ago, and a little more for the longer spans.
        return gap(then) <= max(2, days / 9) ? then.kg - last.kg : nil
    }

    var csv: String {
        let f = ISO8601DateFormatter()
        f.timeZone = .current
        return "date,weight_kg\n" + mine.map { "\(f.string(from: $0.date)),\(String(format: "%.2f", $0.kg))\n" }.joined()
    }
}
