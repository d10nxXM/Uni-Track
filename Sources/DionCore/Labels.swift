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
