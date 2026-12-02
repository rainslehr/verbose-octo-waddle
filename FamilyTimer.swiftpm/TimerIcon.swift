import SwiftUI

/// Picks a picture (an SF Symbol) and a colour for a timer from the words in its label.
/// "Grocery shopping" -> basket, "Screen time" -> computer, "Bedtime" -> bed, and so on.
/// The first word in the label that matches a rule wins, so "Bath then bed" shows the bathtub.
struct TimerIcon {
    let symbol: String
    let color: Color

    static let standard = TimerIcon(symbol: "timer", color: .teal)

    private static let rules: [(words: Set<String>, icon: TimerIcon)] = [
        (["grocery", "groceries", "shopping", "shop", "store", "market", "costco", "target", "errands"],
         TimerIcon(symbol: "basket.fill", color: .green)),
        (["screen", "screens", "screentime", "computer", "ipad", "tablet", "tv", "phone", "video", "videos",
          "youtube", "game", "games", "gaming", "minecraft", "roblox", "fortnite", "switch", "xbox"],
         TimerIcon(symbol: "desktopcomputer", color: .blue)),
        (["bed", "bedtime", "sleep", "nap", "lights", "night"],
         TimerIcon(symbol: "bed.double.fill", color: .indigo)),
        (["bath", "bathtime", "tub"],
         TimerIcon(symbol: "bathtub.fill", color: .cyan)),
        (["shower"],
         TimerIcon(symbol: "shower.fill", color: .cyan)),
        (["teeth", "brush", "toothbrush"],
         TimerIcon(symbol: "mouth.fill", color: .pink)),
        (["homework", "study", "read", "reading", "book", "books", "math", "spelling"],
         TimerIcon(symbol: "book.fill", color: .orange)),
        (["school", "bus"],
         TimerIcon(symbol: "bus.fill", color: .yellow)),
        (["dinner", "lunch", "breakfast", "snack", "eat", "meal", "food"],
         TimerIcon(symbol: "fork.knife", color: .orange)),
        (["leave", "leaving", "car", "drive", "ride", "trip"],
         TimerIcon(symbol: "car.fill", color: .red)),
        (["piano", "music", "guitar", "violin", "practice", "drums", "sing"],
         TimerIcon(symbol: "music.note", color: .purple)),
        (["soccer", "sports", "ball", "baseball", "basketball"],
         TimerIcon(symbol: "soccerball", color: .green)),
        (["outside", "park", "play", "playground", "yard"],
         TimerIcon(symbol: "sun.max.fill", color: .yellow)),
        (["dog", "walk", "puppy"],
         TimerIcon(symbol: "dog.fill", color: .brown)),
        (["chores", "chore", "clean", "cleanup", "tidy", "room", "laundry"],
         TimerIcon(symbol: "house.fill", color: .mint)),
    ]

    static func match(_ label: String) -> TimerIcon {
        let words = label.lowercased().split { !$0.isLetter }.map(String.init)
        for word in words {
            if let rule = rules.first(where: { $0.words.contains(word) }) {
                return rule.icon
            }
        }
        return standard
    }
}
