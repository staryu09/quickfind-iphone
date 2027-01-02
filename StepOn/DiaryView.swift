import SwiftUI

/// The month, with each day showing what was eaten first.
struct DiaryView: View {
    @State private var month = Date.now

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var isThisMonth: Bool { calendar.isDate(month, equalTo: .now, toGranularity: .month) }

    private var weekdays: [String] {
        let names = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(names[first...] + names[..<first])
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Text(month.formatted(.dateTime.month(.wide).year())).font(.title2.bold())
                        Spacer()
                        Button("Previous month", systemImage: "chevron.left") { move(-1) }
                            .frame(width: 44, height: 44)
                        Button("Next month", systemImage: "chevron.right") { move(1) }
                            .frame(width: 44, height: 44)
                            .disabled(isThisMonth)
                    }
                    .labelStyle(.iconOnly)
                    .font(.title3.weight(.semibold))

                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                            Text(name).font(.footnote).foregroundStyle(.secondary)
                        }
                        ForEach(Array(MonthGrid.days(of: month).enumerated()), id: \.offset) { _, date in
                            if let date {
                                NavigationLink(value: DayKey(date)) { DayCell(date: date) }
                                    .buttonStyle(.plain)
                                    .disabled(date > .now)
                            } else {
                                Color.clear
                            }
                        }
                    }

                    NavigationLink(value: DayKey(.now)) {
                        Text("Open today").font(.headline).foregroundStyle(Theme.onAccent).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .navigationTitle("Food diary")
            .navigationDestination(for: DayKey.self) { DayView(key: $0) }
        }
    }

    private func move(_ months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month) ?? month
    }
}

struct DayCell: View {
    @Environment(DiaryStore.self) private var diary
    let date: Date

    var body: some View {
        let day = diary.day(DayKey(date))
        let isToday = Calendar.current.isDateInToday(date)
        let hasPhoto = !day.foods.isEmpty

        Color.clear
            .aspectRatio(0.8, contentMode: .fit)
            .overlay {
                if let food = day.foods.first {
                    PhotoView(url: diary.photo(food.id), pixels: 240)
                        .overlay { Color.black.opacity(0.25) }
                } else if !day.isEmpty {
                    Color(uiColor: .secondarySystemBackground)
                }
            }
            .overlay(alignment: .top) {
                Text(date.formatted(.dateTime.day()))
                    .font(.callout.weight(isToday ? .bold : .medium))
                    .foregroundStyle(hasPhoto ? Color.white : isToday ? Theme.accent : date > .now ? Color.secondary : Color.primary)
                    .padding(.top, 6)
            }
            .overlay(alignment: .bottom) {
                if !day.workouts.isEmpty {
                    Image(systemName: "figure.run")
                        .font(.caption.bold())
                        .foregroundStyle(hasPhoto ? Color.white : Theme.accent)
                        .padding(.bottom, 5)
                }
            }
            .clipShape(.rect(cornerRadius: 10))
            .overlay {
                if isToday { RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.accent, lineWidth: 2) }
            }
            .opacity(date > .now ? 0.5 : 1)
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(day))
    }

    private func label(_ day: Day) -> String {
        var parts = [date.formatted(.dateTime.weekday(.wide).day().month(.wide))]
        if !day.foods.isEmpty { parts.append("\(day.foods.count) food photos") }
        if !day.workouts.isEmpty { parts.append("workout") }
        if !day.comment.isEmpty { parts.append("comment") }
        return parts.joined(separator: ", ")
    }
}
