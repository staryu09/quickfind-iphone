import CoreGraphics
import Foundation
#if PHOTO_ESTIMATES
import FoundationModels
#endif

/// Estimates calories from a photo with the model built into the iPhone. Nothing leaves the phone.
/// Needs Apple's iOS 27 tools to build, so the build recipe turns PHOTO_ESTIMATES on where it has them.
enum FoodEstimator {
    struct Guess {
        let name: String
        let detail: String
        let calories: Int
    }

    #if !PHOTO_ESTIMATES
    static let problem: String? = "This version cannot estimate calories from photos. You can type them in."
    static func estimate(_ image: CGImage, hint: String = "") async -> Guess? { nil }
    #else
    /// Why estimates cannot be made on this phone at the moment, or nil if they can.
    static var problem: String? {
        guard #available(iOS 27, *) else {
            return "Automatic estimates need iOS 27. You can type the calories in."
        }
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.appleIntelligenceNotEnabled):
            return "For automatic estimates, turn on Apple Intelligence in Settings. You can also type the calories in."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still downloading. Until then you can type the calories in."
        default:
            return "This iPhone cannot estimate calories. You can type them in."
        }
    }

    /// Nil when there is no food in the photo or no sensible answer.
    static func estimate(_ image: CGImage, hint: String = "") async -> Guess? {
        guard problem == nil, #available(iOS 27, *) else { return nil }
        let session = LanguageModelSession(instructions: """
            You estimate the calories in photos of meals. List each food and drink you can see once, \
            judge its portion from the plate, bowl, cup or cutlery beside it, and give the kilocalories \
            for that whole portion. Count cooking oil, sauces and dressings with the food they are on.
            """)
        let request = hint.isEmpty
            ? "Estimate the calories in this meal."
            : "Estimate the calories in this meal. The person who ate it describes it as: \(hint)"
        do {
            let meal = try await session.respond(
                generating: Meal.self, options: GenerationOptions(samplingMode: .greedy)
            ) {
                request
                Attachment(image)
            }.content
            let items = meal.items.filter { $0.calories > 0 }
            let total = items.map(\.calories).reduce(0, +)
            guard meal.showsFood, (1...4000).contains(total) else { return nil }
            return Guess(
                name: meal.name,
                detail: items.map { "\($0.name) \($0.calories)" }.joined(separator: ", "),
                calories: Int((Double(total) / 10).rounded()) * 10)
        } catch {
            return nil
        }
    }

    @available(iOS 27, *)
    @Generable
    struct Meal {
        @Guide(description: "Whether the photo shows food or drink")
        var showsFood: Bool
        @Guide(description: "A short everyday name for the meal")
        var name: String
        @Guide(description: "Each food or drink in the photo")
        var items: [Item]
    }

    @available(iOS 27, *)
    @Generable
    struct Item {
        @Guide(description: "The food, in one to three words")
        var name: String
        @Guide(description: "Estimated weight of the portion in grams")
        var grams: Int
        @Guide(description: "Kilocalories in that portion")
        var calories: Int
    }
    #endif
}
