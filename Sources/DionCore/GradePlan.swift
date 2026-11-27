import Foundation

/// What's still needed on the open parts of a subject to reach a grade.
public struct GradePlan: Hashable, Sendable {
    public enum Outcome: Hashable, Sendable {
        /// The points (and every minimum) are already there.
        case reached
        case possible
        /// Not enough points left, or a part's minimum can't be reached anymore.
        case impossible
    }

    public struct Target: Identifiable, Hashable, Sendable {
        public var partID: UUID
        public var name: String
        /// Points still to earn on this part (rounded up to half points).
        public var needed: Double
        /// Points still open on this part.
        public var open: Double
        /// Already has some points (e.g. some homeworks graded), so `needed` is "more".
        public var isPartlyGraded: Bool
        public var id: UUID { partID }
    }

    public var grade: Int
    public var outcome: Outcome
    /// Points still missing for the grade (0 when reached).
    public var pointsNeeded: Double
    public var openPoints: Double
    /// Share of the open points to score on each part, 0–1.
    public var share: Double
    /// Open parts with what each needs. Empty unless `possible`.
    public var targets: [Target]
}

extension Subject {
    /// How to reach `grade`: the same share of every open part, but never less than a part's minimum.
    public func plan(for grade: Int) -> GradePlan {
        let threshold = GradeScale.thresholds.first { $0.grade == grade }?.points ?? passThreshold
        let needed = Swift.max(0, threshold - totalEarned)
        let open = parts.filter { $0.openPoints > 0 }
        // Points each open part must still give to meet its own minimum.
        let floors = open.map { part in Swift.max(0, (part.minPoints ?? 0) - part.earnedPoints) }
        let floorSum = floors.reduce(0, +)

        func result(_ outcome: GradePlan.Outcome, share: Double = 0, targets: [GradePlan.Target] = []) -> GradePlan {
            GradePlan(grade: grade, outcome: outcome, pointsNeeded: needed, openPoints: totalOpen,
                      share: share, targets: targets)
        }

        if parts.contains(where: \.minimumMissed) || needed > totalOpen + 1e-9 { return result(.impossible) }
        if needed <= 0 && floorSum <= 0 { return result(.reached) }

        // Smallest share r so that sum(max(r · open, floor)) covers what's needed.
        func total(_ r: Double) -> Double {
            zip(open, floors).reduce(0) { $0 + Swift.max(r * $1.0.openPoints, $1.1) }
        }
        var low = 0.0, high = 1.0
        for _ in 0..<50 {
            let mid = (low + high) / 2
            if total(mid) >= needed { high = mid } else { low = mid }
        }
        let share = needed <= 0 ? 0 : high

        let targets = zip(open, floors).map { part, floor in
            let raw = Swift.max(share * part.openPoints, floor)
            // Round up to half points, but never above what's open.
            let rounded = Swift.min(part.openPoints, (raw * 2 - 1e-9).rounded(.up) / 2)
            return GradePlan.Target(partID: part.id, name: part.name, needed: Swift.max(0, rounded),
                                    open: part.openPoints, isPartlyGraded: part.earnedPoints > 0 || part.lostPoints > 0)
        }
        return result(.possible, share: share, targets: targets)
    }

    /// The grade to show first in the calculator: the next one above the current points, or 10.
    public var suggestedTargetGrade: Int {
        if passStatus != .passed { return 6 }
        return nextGrade?.grade ?? currentGrade
    }
}
