import Foundation

/// Deals tips like a shuffled pack of cards: each one is seen once before any comes round again.
enum Tips {
    static func next(defaults: UserDefaults = .standard) -> String {
        var deck = (defaults.array(forKey: "tipDeck2") as? [Int] ?? []).filter(all.indices.contains)
        if deck.isEmpty {
            deck = all.indices.shuffled()
            // The next one dealt is the last in the deck. Do not open a new deck on the tip just shown.
            if deck.last == defaults.object(forKey: "tipLast2") as? Int { deck.swapAt(0, deck.count - 1) }
        }
        let pick = deck.removeLast()
        defaults.set(deck, forKey: "tipDeck2")
        defaults.set(pick, forKey: "tipLast2")
        return all[pick]
    }

    static let all = [
        // Eating
        "Keep a water bottle nearby and sip regularly.",
        "Add a fruit or vegetable to one meal today.",
        "Keep an easy, filling snack handy, like yogurt or fruit.",
        "Eat slowly and pause when you feel comfortably full.",
        "Plan one simple meal before you get hungry.",
        "Have some protein at breakfast. It helps you stay full until lunch.",
        "Fill half your plate with vegetables or salad at dinner.",
        "Choose wholegrain bread, rice or pasta. The fibre keeps you full for longer.",
        "Swap one sugary drink for water or sparkling water today.",
        "Put fruit where you can see it, and treats where you cannot.",
        "Serve your meal on a plate instead of eating from the packet.",
        "Cook extra tonight so tomorrow's lunch is healthy and ready to go.",
        "Write a shopping list and try not to shop hungry.",
        "Add beans, lentils or chickpeas to a meal. They are filling and low in fat.",
        "Grill, bake or steam tonight instead of frying.",
        "Ask for sauces and dressings on the side, then add what you need.",
        "Eating out? Look at the menu first and choose before you arrive hungry.",
        "Do not skip meals. Getting too hungry makes it harder to choose well later.",
        "Start dinner with a salad or a vegetable soup.",
        "Measure the oil once when you cook. It is easy to pour more than you think.",
        "Want something sweet? Try berries with yogurt first.",
        "Use a smaller bowl for snacks like chips and nuts.",
        "Wait ten minutes before seconds. If you are still hungry, go for it.",
        "Have the treat you really want, enjoy it, and carry on with your day.",
        "Keep frozen vegetables on hand for quick, healthy dinners.",
        "Lean protein like chicken, fish, tofu or eggs makes a meal more filling.",
        "Check the label. Some healthy-looking snacks have a lot of added sugar.",
        "Eat without a screen today. You will notice sooner when you are full.",
        "Flavour food with herbs, spices, garlic or lemon instead of extra butter or oil.",
        "Take a photo of your meal before you eat. It helps you stay aware of your choices.",

        // Exercise
        "Take a 10-minute walk after a meal.",
        "Take the stairs instead of the lift today.",
        "Put your workout in your calendar like any other appointment.",
        "Lay out your workout clothes tonight so tomorrow starts easily.",
        "Short on time? Ten minutes on the treadmill still counts.",
        "Add a small incline on the treadmill to work harder without going faster.",
        "Try intervals: one minute brisk, one minute easy, and repeat.",
        "Do two strength sessions this week. They help you keep muscle while you lose weight.",
        "Squats, wall push-ups and lunges need no equipment. Try ten of each.",
        "Save a favourite show or playlist for the treadmill.",
        "Walk while you take your next phone call.",
        "Beat last week by just five minutes.",
        "Choose exercise you enjoy. The best workout is the one you will repeat.",
        "Ask someone to train with you. It is harder to skip when a friend is waiting.",
        "Park a little further away and walk the rest.",
        "Warm up for five minutes first. Your workout will feel better for it.",
        "Stand up and move for a few minutes every hour.",
        "Take a rest day when you need one. Recovery makes you stronger.",
        "Aim for about 30 minutes of movement today. You can split it into three tens.",
        "Not in the mood? Start with five minutes, then decide.",
        "Dance to three songs in a row. That is a workout too.",
        "Go a little further or a little faster than last time, not both.",

        // Losing weight
        "Aim for a steady routine, not a perfect day.",
        "If you slip, just make your next choice a helpful one.",
        "Look at the trend, not one day's number.",
        "Slow and steady weight loss is easier to keep off.",
        "Your weight can jump overnight from water and salt. That is not fat gain.",
        "Weigh in at the same time of day for a fairer comparison.",
        "Small changes add up. One less sugary drink a day makes a difference.",
        "Food and exercise work best together. Do a little of both today.",
        "Poor sleep can make you hungrier. An early night helps your goal.",
        "Set a goal for the week you can control, like three walks.",
        "A plateau is normal. Keep your routine going and give it time.",
        "Clothes can feel looser before the scale moves. Notice that too.",
        "Keep up your food diary today. Writing it down helps you spot patterns.",
        "Plan for the tricky time of day. Have a healthy snack ready for it.",
        "Ask yourself: am I hungry, or just bored or tired?",
        "One big meal will not undo your progress. Go back to normal at the next one.",
        "Skip the crash diet. Habits you can live with are the ones that last.",
        "Plan your weekend meals. Weekends count too.",
        "Losing even a little is progress worth being proud of.",
        "Change one habit at a time and let it stick before adding another.",

        // Motivation
        "Every workout you finish is a win.",
        "Remember why you started.",
        "Small steps, repeated often, take you a long way.",
        "You do not need motivation to start. Start, and motivation follows.",
        "Discipline is choosing what you want most over what you want now.",
        "One healthy choice makes the next one easier.",
        "You have done hard things before. You can do this too.",
        "Look how far you have come, not only how far there is to go.",
        "Progress is still progress, even when it is slow.",
        "Nobody regrets the walk they went on.",
        "You are one workout away from a better mood.",
        "Show up today, even if you only do half.",
        "Each healthy meal is a vote for the person you want to be.",
        "Be patient. Results come after the routine.",
        "A hard week does not undo the good ones. Keep going.",
        "Strong, healthy and confident. That is where you are heading.",
        "Do it for how you will feel afterwards.",
        "Do not compare your progress with anyone else's. Compare it with your own last month.",
        "You are building habits that will last well past the goal.",
        "Keep the promise you made to yourself today.",
        "Every day is a new chance to get back on track.",
        "Be proud of the effort, not only the number.",
        "Your future self will thank you for today.",
        "You are stronger than the craving. It will pass.",
    ]
}
