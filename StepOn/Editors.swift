import SwiftUI

struct FoodEditor: View {
    @Environment(DiaryStore.self) private var diary
    @Environment(\.dismiss) private var dismiss
    let key: DayKey
    @State var food: Food
    @State private var calories: String
    @State private var working = false
    @State private var failed = false

    init(key: DayKey, food: Food) {
        self.key = key
        _food = State(initialValue: food)
        _calories = State(initialValue: food.calories.map(String.init) ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotoView(url: diary.photo(food.id), pixels: 1200)
                        .aspectRatio(4 / 3, contentMode: .fit)
                        .listRowInsets(EdgeInsets())
                }
                Section {
                    TextField("What is it?", text: $food.name, axis: .vertical)
                    CaloriesField(text: $calories)
                } footer: {
                    if !food.detail.isEmpty { Text("Estimated from: \(food.detail)") }
                }
                if FoodEstimator.problem == nil {
                    Section {
                        Button(action: estimate) {
                            HStack {
                                Text(working ? "Estimating" : "Estimate from the photo")
                                if working { Spacer(); ProgressView() }
                            }
                        }
                        .disabled(working)
                    } footer: {
                        Text(failed
                             ? "No estimate this time. Describe the meal above and try again, or type the calories."
                             : "Describing the meal first helps, such as \"large bowl of beef pho\". Photos cannot show hidden oil or sugar, so treat this as a rough guide.")
                    }
                }
                Section {
                    Button("Delete photo", role: .destructive) {
                        diary.delete(food, on: key)
                        dismiss()
                    }
                }
            }
            .navigationTitle("Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
    }

    private func estimate() {
        working = true
        failed = false
        let url = diary.photo(food.id)
        Task {
            let image = await Task.detached { PhotoFile.read(url, pixels: 1600) }.value
            if let image, let guess = await FoodEstimator.estimate(image, hint: food.name) {
                if food.name.isEmpty { food.name = guess.name }
                food.detail = guess.detail
                food.calories = guess.calories
                food.isEstimate = true
                calories = String(guess.calories)
            } else {
                failed = true
            }
            working = false
        }
    }

    private func save() {
        let typed = Int(calories)
        if typed != food.calories {
            // Her own number replaces the estimate and its breakdown.
            food.isEstimate = false
            food.detail = ""
        }
        food.calories = typed
        diary.save(food, on: key)
        dismiss()
    }
}

struct WorkoutEditor: View {
    @Environment(DiaryStore.self) private var diary
    @Environment(\.dismiss) private var dismiss
    let key: DayKey
    let workout: Workout
    @State private var calories: String

    init(key: DayKey, workout: Workout) {
        self.key = key
        self.workout = workout
        _calories = State(initialValue: workout.calories.map(String.init) ?? "")
    }

    private var isSaved: Bool { diary.day(key).workouts.contains { $0.id == workout.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CaloriesField(text: $calories)
                } footer: {
                    if workout.hasPhoto {
                        Text(workout.calories == nil
                             ? "The number could not be read from the photo, so type it in."
                             : "Check this matches the calories in the photo.")
                    }
                }
                if workout.hasPhoto {
                    Section {
                        PhotoView(url: diary.photo(workout.id), pixels: 1200)
                            .aspectRatio(4 / 3, contentMode: .fit)
                            .listRowInsets(EdgeInsets())
                    }
                }
                if isSaved {
                    Section {
                        Button("Delete workout", role: .destructive) {
                            diary.delete(workout, on: key)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Treadmill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var saved = workout
                        saved.calories = Int(calories)
                        diary.save(saved, on: key)
                        dismiss()
                    }
                    .disabled(Int(calories) == nil)
                }
            }
        }
    }
}

struct CaloriesField: View {
    @Binding var text: String

    var body: some View {
        LabeledContent("Calories") {
            TextField("Calories", text: $text, prompt: Text("0"))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .onChange(of: text) { _, new in
            let digits = String(new.filter { ("0"..."9").contains($0) }.prefix(4))
            if digits != new { text = digits }
        }
    }
}
