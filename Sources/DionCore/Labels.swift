import Foundation

extension ClassSlot.Kind {
    public var label: String {
        switch self {
        case .lecture: "Lecture"
        case .practical: "Practical"
        case .lab: "Lab"
        }
    }
}

/// "Today", "Tomorrow", "5 days", "2d ago".
public func daysLeftText(_ days: Int) -> String {
    switch days {
    case ..<0: "\(-days)d ago"
    case 0: "Today"
    case 1: "Tomorrow"
    default: "\(days) days"
    }
}

/// Badge letters for a subject: the first letter of each word, at most `limit`.
/// Short words (1–2 letters, like "u", "i", "za") are skipped unless they're numbers,
/// so "Programski Jezici" → "PJ", "Uvod u računarske mreže" → "URM", "Matematika 1" → "M1", "IT" → "IT".
public func initials(_ name: String, limit: Int = 3) -> String {
    let words = name.split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "/" })
    guard !words.isEmpty else { return "" }
    let meaningful = words.filter { $0.count > 2 || $0.allSatisfy(\.isNumber) }
    // Only short words (e.g. "IT"): show the first one as it is.
    guard !meaningful.isEmpty else { return String(words[0].prefix(limit)).uppercased() }
    return meaningful.prefix(limit).map { word in
        word.allSatisfy(\.isNumber) ? String(word) : String(word.prefix(1)).uppercased()
    }.joined()
}
