#if DEBUG
import SwiftUI

/// Made-up data for checking the screens in a simulator. Left out of the app that gets installed.
enum Demo {
    static let screen = ProcessInfo.processInfo.environment["STEPON_DEMO"]

    static let folder: URL = {
        let url = URL.temporaryDirectory.appending(path: "demo")
        try? FileManager.default.removeItem(at: url)
        return url
    }()

    static let store: ReadingStore = {
        let store = ReadingStore(folder: folder)
        for i in 0..<100 {
            let wobble = [0.3, -0.2, 0.1, -0.4, 0.2, 0.0, 0.25][i % 7]
            _ = store.add(kg: 68.9 - Double(i) * 0.04 + wobble, at: .now.addingTimeInterval(Double(i - 99) * 86_400 - 1_200))
        }
        return store
    }()

    static let diary: DiaryStore = {
        let diary = DiaryStore(folder: folder)
        let meals = [("Yoghurt and berries", "Yoghurt 150, berries 60, granola 130", 340),
                     ("Chicken rice bowl", "Rice 210, chicken 230, greens 40, dressing 70", 550),
                     ("Salmon and vegetables", "Salmon 280, potatoes 160, broccoli 50", 490)]
        for back in [0, 1, 2, 4, 5, 8, 9, 12] {
            let key = DayKey(.now.addingTimeInterval(Double(-back) * 86_400))
            for (i, meal) in meals.enumerated() where back != 5 {
                let food = Food(name: meal.0, detail: meal.1, calories: back == 0 && i == 2 ? nil : meal.2, isEstimate: true)
                try? picture(hue: Double((back * 3 + i * 4) % 12) / 12).write(to: diary.photo(food.id))
                diary.save(food, on: key)
            }
            if back % 2 == 0 || back == 5 { diary.save(Workout(calories: 312), on: key) }
            diary.setComment("Felt good after the walk.", on: key)
        }
        return diary
    }()

    private static func picture(hue: Double) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600)).jpegData(withCompressionQuality: 0.8) { c in
            UIColor(hue: hue, saturation: 0.25, brightness: 0.85, alpha: 1).setFill()
            c.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
            UIColor.white.setFill()
            c.cgContext.fillEllipse(in: CGRect(x: 160, y: 60, width: 480, height: 480))
            UIColor(hue: hue, saturation: 0.7, brightness: 0.75, alpha: 1).setFill()
            c.cgContext.fillEllipse(in: CGRect(x: 240, y: 140, width: 320, height: 320))
        }
    }

    @ViewBuilder static var view: some View {
        switch screen {
        case "diary": DiaryView()
        case "day": NavigationStack { DayView(key: DayKey(.now)) }
        case "food": FoodEditor(key: DayKey(.now), food: diary.day(DayKey(.now)).foods[1])
        case "workout": WorkoutEditor(key: DayKey(.now), workout: diary.day(DayKey(.now)).workouts[0])
        case "find": FindView()
        default: HomeView()
        }
    }
}
#endif
