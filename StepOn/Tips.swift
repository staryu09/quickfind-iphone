import Foundation

/// Deals tips like a shuffled pack of cards: each one is seen once before any comes round again.
enum Tips {
    static func next(defaults: UserDefaults = .standard) -> String {
        var deck = (defaults.array(forKey: "tipDeck") as? [Int] ?? []).filter(all.indices.contains)
        if deck.isEmpty {
            deck = all.indices.shuffled()
            // The next one dealt is the last in the deck. Do not open a new deck on the tip just shown.
            if deck.last == defaults.object(forKey: "tipLast") as? Int { deck.swapAt(0, deck.count - 1) }
        }
        let pick = deck.removeLast()
        defaults.set(deck, forKey: "tipDeck")
        defaults.set(pick, forKey: "tipLast")
        return all[pick]
    }

    static let all = [
        // Eating
        "Keep a water bottle nearby and sip regularly.",
        "Add a fruit or vegetable to one meal today.",
        "Keep an easy, filling snack handy, like yogurt or fruit.",
        "Eat slowly and pause when you feel comfortably full.",
        "Plan one simple meal before you get hungry.",
        "Include some protein at breakfast to stay full for longer.",
        "Fill half your plate with vegetables or salad at dinner.",
        "Try wholegrain bread, rice or pasta for your next meal.",
        "Put fruit where you can see it, so it is the easy choice.",
        "Serve your meal on a plate and sit down to enjoy it.",
        "Cook a little extra tonight so tomorrow's lunch is sorted.",
        "Write a short shopping list before you go to the shops.",
        "Frozen vegetables count, and they are ready in minutes.",
        "Eat regular meals. It is easier to choose well when you are not too hungry.",
        "Add beans, lentils or chickpeas to a soup, salad or curry.",
        "Swap one sugary drink for sparkling water with lemon or lime.",
        "Put the phone away for one meal and notice the flavours.",
        "Make your favourite meal at home and add an extra vegetable.",
        "Have the treat you really want, and enjoy it without guilt.",
        "Use herbs, spices, garlic or citrus to make simple food taste great.",
        "Eating out? Pick something you will love and add a side of vegetables.",
        "A handful of nuts makes a quick and satisfying snack.",
        "No food is off limits. Balance across the week is what counts.",
        "Wash and chop some vegetables now, and thank yourself later.",
        "Try one new recipe this week.",
        "Still hungry? It is fine to have more. Start with the vegetables or protein.",

        // Moving
        "Take a 10-minute walk after a meal.",
        "Take the stairs once today.",
        "Put on a song you love and move until it ends.",
        "Get off one stop early, or park a little further away.",
        "Stand up and stretch between tasks.",
        "Walk while you take your next phone call.",
        "Choose movement you enjoy. That is the kind you will keep doing.",
        "Ask someone to join you for a walk today.",
        "Five minutes of movement still counts.",
        "Lay out your walking shoes tonight so tomorrow starts easily.",
        "Try a couple of strength exercises this week. Strong feels good.",
        "Step outside for some daylight and fresh air.",
        "Rest days are part of the plan too.",
        "Explore a street or park you have never walked through.",

        // Sleep and stress
        "Aim for a regular bedtime tonight. Good sleep makes good choices easier.",
        "Put your phone down a little earlier and let your mind slow down.",
        "Take three slow breaths before your next meal.",
        "Stressful day? A short walk or a chat with a friend can help.",
        "Do one thing today just because it makes you happy.",
        "Tired? An early night may be the best thing you do today.",
        "Ten quiet minutes to yourself is time well spent.",

        // Habits
        "Aim for a steady routine, not a perfect day.",
        "If you slip, just make your next choice a helpful one.",
        "Pick one small habit today and make it easy.",
        "Attach a new habit to something you already do, like making coffee.",
        "Look at the trend, not one day's number.",
        "Weight moves up and down with water, salt and sleep. That is normal.",
        "Ask for help or company. It is easier together.",
        "Make the helpful choice the easy choice.",
        "Notice one thing that went well today.",
        "Slow progress lasts. There is no need to rush.",
        "Missed a day? Today is a fine day to carry on.",
        "Think about what you can add today, not only what to cut.",
        "Celebrate a win that has nothing to do with the scale.",

        // Motivation
        "You are more than a number on a scale.",
        "Small steps, repeated often, take you a long way.",
        "You have done hard things before. You can do this too.",
        "Be as kind to yourself as you would be to a friend.",
        "Progress is still progress, even when it is quiet.",
        "Start where you are and use what you have.",
        "Your body does a lot for you every day. Look after it.",
        "Be proud of showing up today.",
        "One good choice is enough to get going.",
        "You do not need to feel motivated to take a small first step.",
        "Every day is a new chance, and none of them has to be perfect.",
        "Do it for how you want to feel.",
        "Keep going. Future you is already grateful.",
        "You are allowed to enjoy this.",
        "A tough week does not undo the good ones.",
        "Trust the routine. It is working even on the slow days.",
        "Look how far you have come, not only how far there is to go.",
        "You are doing better than you think.",
        "Confidence grows each time you keep a promise to yourself.",
        "Take it one day, one meal and one walk at a time.",
    ]
}
