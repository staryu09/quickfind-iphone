import Charts
import SwiftUI

struct HomeView: View {
    @Environment(ReadingStore.self) private var store
    @Environment(ScaleLink.self) private var link
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingScale = false
    @State private var tip = ""
    @State private var needsTip = true

    private var live: Double? {
        if case .weighing(let kg) = link.phase, store.counts(kg) { return kg }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    countdown
                    readout
                    if !tip.isEmpty { tipCard }
                    ForEach(store.waiting) { HeldCard(reading: $0) }
                    if store.mine.count > 1 {
                        LostTable()
                        TrendChart()
                    }
                    if !store.mine.isEmpty { recent }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Scale", systemImage: "gearshape") { showingScale = true }
                }
            }
            .sheet(isPresented: $showingScale) { ScaleView() }
            .sensoryFeedback(.success, trigger: store.all.count) { old, new in new > old }
            .task { Notices.askPermission() }
            .onChange(of: scenePhase, initial: true) { _, phase in
                // A new tip each time the app is opened, but not when Control Center is pulled down.
                if phase == .background { needsTip = true }
                if phase == .active, needsTip {
                    tip = Tips.next()
                    needsTip = false
                }
            }
        }
    }

    // MARK: Countdown and tip

    @ViewBuilder private var countdown: some View {
        if let days = Wedding.daysToGo() {
            let unit = days == 1 ? "day" : "days"
            let title = days == 0 ? "Today is our wedding day" : "\(days) \(unit) until our wedding"
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.accent)
                Text(Wedding.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var tipCard: some View {
        Text(tip)
            .font(.title3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 16))
    }

    // MARK: The number

    private var readout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text((live ?? store.mine.last?.kg).map(kilos) ?? "–")
                    .font(.system(size: 92, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(live == nil ? Color.primary : Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("kg").font(.title2).foregroundStyle(.secondary)
            }
            .animation(.snappy, value: live)
            .accessibilityElement(children: .combine)

            Text(caption).font(.headline)
            Text(status).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.top, 8)
    }

    private var caption: String {
        if live != nil { return "Weighing" }
        guard let last = store.mine.last else { return "Step on the scale to begin" }
        let when = last.date.formatted(.relative(presentation: .named))
        let before = store.mine.dropLast().last
        return before.map { "\(change(last.kg - $0.kg)), \(when)" } ?? "First weigh-in, \(when)"
    }

    private var status: String {
        switch link.phase {
        case .bluetoothOff: "Bluetooth is off, so weigh-ins will be missed"
        case .notAllowed: "Bluetooth is not allowed for this app. Turn it on in Settings."
        case .searching: "Looking for your scale. Step on to wake it."
        case .connected, .weighing: "Scale connected"
        case .waiting, .idle: "Ready for the next time you step on"
        }
    }

    // MARK: Latest few

    private var recent: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(store.mine.suffix(5).reversed()) { reading in
                ReadingRow(reading: reading).padding(.vertical, 12)
                Divider()
            }
            NavigationLink("All \(store.mine.count) weigh-ins") { HistoryView() }
                .frame(minHeight: 48)
        }
    }
}

struct ReadingRow: View {
    let reading: Reading

    var body: some View {
        HStack {
            Text(reading.date.formatted(.dateTime.weekday().day().month().hour().minute()))
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(kilos(reading.kg)) kg").monospacedDigit().fontWeight(.medium)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A weight that was probably someone else's.
struct HeldCard: View {
    @Environment(ReadingStore.self) private var store
    let reading: Reading

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Was \(kilos(reading.kg)) kg you?").font(.headline)
            Text("\(reading.date.formatted(date: .abbreviated, time: .shortened)). It is a long way from your last weight, so it has not been counted.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack {
                Button { store.accept(reading) } label: { Text("Keep it").foregroundStyle(Theme.onAccent) }
                    .buttonStyle(.borderedProminent)
                Button("Discard") { store.delete(reading) }.buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 16))
    }
}

/// What has been lost over each period, counting back from the latest weigh-in.
struct LostTable: View {
    @Environment(ReadingStore.self) private var store

    private let periods: [(name: String, days: Double?)] = [
        ("7 days", 7), ("30 days", 30), ("90 days", 90), ("All time", nil),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Weight trend").font(.headline).padding(.bottom, 4)
            ForEach(periods, id: \.name) { period in
                HStack {
                    Text(period.name)
                    Spacer()
                    Text(text(store.lost(days: period.days)))
                        .monospacedDigit()
                        .fontWeight(.medium)
                        .foregroundStyle(store.lost(days: period.days) == nil ? Color.secondary : Color.primary)
                }
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
                Divider()
            }
        }
    }

    private func text(_ lost: Double?) -> String {
        guard let lost else { return "Not enough weigh-ins yet" }
        if abs(lost) < 0.05 { return "No change" }
        return "\(kilos(abs(lost))) kg \(lost > 0 ? "lost" : "gained")"
    }
}

struct TrendChart: View {
    enum Span: String, CaseIterable, Identifiable {
        case month = "1 month", quarter = "3 months", year = "1 year", all = "All"
        var id: Self { self }
        var days: Double? {
            switch self {
            case .month: 30
            case .quarter: 91
            case .year: 365
            case .all: nil
            }
        }
    }

    @Environment(ReadingStore.self) private var store
    @State private var span = Span.month

    var body: some View {
        let start = span.days.map { Date.now.addingTimeInterval(-$0 * 86_400) } ?? .distantPast
        let dots = store.mine.filter { $0.date >= start }
        let line = store.trend.filter { $0.date >= start }
        let low = dots.map(\.kg).min() ?? 0
        let high = dots.map(\.kg).max() ?? 1

        VStack(alignment: .leading, spacing: 16) {
            Picker("Period", selection: $span) {
                ForEach(Span.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if let average = store.trend.last?.kg {
                Text(summary(average)).font(.subheadline)
            }

            if dots.isEmpty {
                Text("No weigh-ins in this period")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 220)
            } else {
                Chart {
                    ForEach(dots) { reading in
                        PointMark(x: .value("Date", reading.date), y: .value("Weight", reading.kg))
                            .symbolSize(20)
                            .foregroundStyle(Color.secondary.opacity(0.5))
                    }
                    ForEach(line) { reading in
                        LineMark(x: .value("Date", reading.date), y: .value("7-day average", reading.kg))
                            .interpolationMethod(.monotone)
                            .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .chartYScale(domain: (low - 1)...(high + 1))
                .frame(height: 220)
                Text("Dots are weigh-ins. The line is the 7-day average.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func summary(_ average: Double) -> String {
        "7-day average \(kilos(average)) kg"
    }
}
