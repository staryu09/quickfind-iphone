import SwiftUI

/// Everything for one day: food photos, treadmill and a comment.
struct DayView: View {
    @Environment(DiaryStore.self) private var diary
    let key: DayKey

    @State private var editingFood: Food?
    @State private var editingWorkout: Workout?
    @State private var photoFailed = false
    @FocusState private var commenting: Bool

    var body: some View {
        let day = diary.day(key)
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                if day.eaten > 0 || day.burnt > 0 { totals(day) }
                food(day)
                treadmill(day)
                comment(day)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(key.date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { commenting = false }
            }
        }
        .sheet(item: $editingFood) { FoodEditor(key: key, food: $0) }
        .sheet(item: $editingWorkout) { WorkoutEditor(key: key, workout: $0) }
        .alert("That photo could not be added", isPresented: $photoFailed) {}
    }

    private func totals(_ day: Day) -> some View {
        HStack(alignment: .top, spacing: 32) {
            if day.eaten > 0 {
                total(day.eaten, day.uncounted == 0 ? "calories eaten, roughly" : "calories eaten so far, \(day.uncounted) not counted")
            }
            if day.burnt > 0 { total(day.burnt, "calories burnt on the treadmill") }
        }
    }

    private func total(_ calories: Int, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(calories.formatted())
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .monospacedDigit()
            Text(text).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Food

    private func food(_ day: Day) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Food").font(.title2.bold())
            ForEach(day.foods) { food in
                Button { editingFood = food } label: { FoodRow(food: food) }
                    .buttonStyle(.plain)
            }
            AddPhotoButtons(limit: 10) { addFood($0) }
            if let problem = FoodEstimator.problem {
                Text(problem).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func addFood(_ photos: [Data]) {
        var added: [(UUID, CGImage)] = []
        for data in photos {
            let food = Food()
            guard let image = PhotoFile.save(data, to: diary.photo(food.id)) else { photoFailed = true; continue }
            diary.save(food, on: key)
            added.append((food.id, image))
        }
        guard FoodEstimator.problem == nil else { return }
        diary.estimating.formUnion(added.map(\.0))
        Task {
            for (id, image) in added {
                if let guess = await FoodEstimator.estimate(image) {
                    diary.fill(id, name: guess.name, detail: guess.detail, calories: guess.calories, on: key)
                }
                diary.estimating.remove(id)
            }
        }
    }

    // MARK: Treadmill

    private func treadmill(_ day: Day) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Treadmill").font(.title2.bold())
            ForEach(day.workouts) { workout in
                Button { editingWorkout = workout } label: { WorkoutRow(workout: workout) }
                    .buttonStyle(.plain)
            }
            AddPhotoButtons(limit: 1) { addWorkout($0[0]) }
            Button("Type the calories instead") { editingWorkout = Workout() }
                .frame(minHeight: 44)
        }
    }

    private func addWorkout(_ data: Data) {
        var workout = Workout(hasPhoto: true)
        guard let image = PhotoFile.save(data, to: diary.photo(workout.id)) else { photoFailed = true; return }
        Task {
            workout.calories = await Task.detached {
                TreadmillReader.calories(in: TreadmillReader.pieces(in: image))
            }.value
            diary.save(workout, on: key)
            // Always shown for checking, because a screen can be misread.
            editingWorkout = workout
        }
    }

    // MARK: Comment

    private func comment(_ day: Day) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comment").font(.title2.bold())
            TextField("How was today?", text: Binding(
                get: { day.comment },
                set: { diary.setComment($0, on: key) }
            ), axis: .vertical)
            .lineLimit(3...)
            .focused($commenting)
            .padding(14)
            .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 12))
        }
    }
}

struct FoodRow: View {
    @Environment(DiaryStore.self) private var diary
    let food: Food

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PhotoView(url: diary.photo(food.id), pixels: 1200)
                .aspectRatio(4 / 3, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
            HStack(alignment: .firstTextBaseline) {
                Text(food.name.isEmpty ? "Add a name" : food.name)
                    .foregroundStyle(food.name.isEmpty ? Color.secondary : Color.primary)
                Spacer()
                if diary.estimating.contains(food.id) {
                    Text("Estimating").foregroundStyle(.secondary)
                    ProgressView()
                } else if let calories = food.calories {
                    Text("\(food.isEstimate ? "about " : "")\(calories.formatted()) cal").monospacedDigit()
                } else {
                    Text("Add calories").foregroundStyle(Theme.accent)
                }
            }
            .font(.headline)
            if !food.detail.isEmpty {
                Text(food.detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct WorkoutRow: View {
    @Environment(DiaryStore.self) private var diary
    let workout: Workout

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if workout.hasPhoto {
                    PhotoView(url: diary.photo(workout.id), pixels: 300)
                } else {
                    Image(systemName: "figure.run")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(uiColor: .secondarySystemBackground))
                }
            }
            .frame(width: 72, height: 72)
            .clipShape(.rect(cornerRadius: 12))

            if let calories = workout.calories {
                Text("\(calories.formatted()) cal burnt").font(.headline).monospacedDigit()
            } else {
                Text("Add calories").font(.headline).foregroundStyle(Theme.accent)
            }
            Spacer()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
