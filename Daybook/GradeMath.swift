import Foundation

/// One assignment, as the grade calculator needs it. `score` is nil when it is still ungraded.
struct GradeWork: Hashable {
    let id: Int
    let pointsPossible: Double
    /// Nil when the submission is not graded yet. Ungraded work is left out of the current score.
    let score: Double?
    /// Excused submissions and assignments omitted from the final grade.
    let excluded: Bool
}

/// One assignment group, including the teacher's drop rules and weight.
struct GradeGroup: Hashable, Identifiable {
    let id: Int
    let name: String
    /// Percent of the course this group is worth, when the course uses group weights.
    let weight: Double
    let dropLowest: Int
    let dropHighest: Int
    /// Assignment ids the teacher marked never-drop.
    let neverDrop: Set<Int>
    let assignments: [GradeWork]
}

/// A course's groups and whether those weights actually apply.
struct GradeCourse: Hashable {
    let applyWeights: Bool
    let groups: [GradeGroup]
}

/// The scored result for one group, after drop rules.
struct GradeGroupScore: Hashable, Identifiable {
    let id: Int
    let name: String
    let weight: Double
    let earned: Double
    let possible: Double
    /// Nil when nothing in the group counts yet.
    let percent: Double?
    let dropped: Int
}

/// Course total plus each group's contribution. Percents are rounded to two decimals, as Canvas does.
struct GradeBreakdown: Hashable {
    let appliesWeights: Bool
    let groups: [GradeGroupScore]
    let earned: Double
    let possible: Double
    let percent: Double?
}

/// Which number Daybook shows for a class.
struct GradeChoice: Hashable {
    let score: Double?
    /// Set only when the class is graded from outcome averages instead of a posted percent.
    let mastery: Double?
    let estimated: Bool
    let breakdown: GradeBreakdown?

    /// A posted Canvas score wins. Outcome averages are used only when Canvas has no current
    /// score, which is how a 0–4 mastery class shows up. Groups fill in the rest.
    static func resolve(posted: Double?, masteryAverage: Double?, breakdown: GradeBreakdown?, masteryMax: Double = 4) -> GradeChoice {
        if let posted {
            return GradeChoice(score: posted, mastery: nil, estimated: false, breakdown: breakdown)
        }
        if let masteryAverage {
            return GradeChoice(
                score: masteryAverage / masteryMax * 100,
                mastery: masteryAverage,
                estimated: false,
                breakdown: nil
            )
        }
        if let percent = breakdown?.percent {
            return GradeChoice(score: percent, mastery: nil, estimated: true, breakdown: breakdown)
        }
        return GradeChoice(score: nil, mastery: nil, estimated: false, breakdown: breakdown)
    }

    /// True when the only grade signal is an outcome average, so group totals are not the grade.
    static func usesMastery(posted: Double?, masteryAverage: Double?) -> Bool {
        posted == nil && masteryAverage != nil
    }
}

enum GradeMath {
    /// Current score: ungraded work is ignored, excused and omitted work is ignored, then drop rules run.
    /// Group weights apply only when the course asks for them. A group with nothing graded is left out,
    /// and the remaining weights are scaled up to 100 when they sum to less than that.
    static func score(_ course: GradeCourse) -> GradeBreakdown {
        let groups = course.groups.map(scoreGroup)
        let earned = groups.reduce(0) { $0 + $1.earned }
        let possible = groups.reduce(0) { $0 + $1.possible }
        let percent = course.applyWeights ? weightedPercent(groups) : pointsPercent(earned: earned, possible: possible)
        return GradeBreakdown(
            appliesWeights: course.applyWeights,
            groups: groups,
            earned: earned,
            possible: possible,
            percent: percent
        )
    }

    private static func scoreGroup(_ group: GradeGroup) -> GradeGroupScore {
        let counted = group.assignments.filter { $0.score != nil && !$0.excluded }
        let pool = counted.map {
            Attempt(id: $0.id, score: $0.score ?? 0, possible: max($0.pointsPossible, 0))
        }
        let kept = drop(pool, lowest: max(group.dropLowest, 0), highest: max(group.dropHighest, 0), never: group.neverDrop)
        let keptIds = Set(kept.map(\.id))
        let earned = kept.reduce(0) { $0 + $1.score }
        let possible = kept.reduce(0) { $0 + $1.possible }
        return GradeGroupScore(
            id: group.id,
            name: group.name,
            weight: group.weight,
            earned: earned,
            possible: possible,
            percent: pointsPercent(earned: earned, possible: possible),
            dropped: counted.filter { !keptIds.contains($0.id) }.count
        )
    }

    /// Percent from points. Nil when there is nothing to divide by.
    private static func pointsPercent(earned: Double, possible: Double) -> Double? {
        guard possible > 0 else { return nil }
        return round2(earned / possible * 100)
    }

    /// Canvas's percent scheme: sum of (group fraction × weight), scaled up when the graded groups sum to under 100.
    private static func weightedPercent(_ groups: [GradeGroupScore]) -> Double? {
        let graded = groups.filter { $0.possible > 0 && $0.weight > 0 }
        let weight = graded.reduce(0) { $0 + $1.weight }
        guard weight > 0 else { return nil }
        let raw = graded.reduce(0) { $0 + ($1.earned / $1.possible) * $1.weight }
        let scaled = weight < 100 ? raw / weight * 100 : raw
        return round2(scaled)
    }

    private static func round2(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }

    private struct Attempt {
        let id: Int
        let score: Double
        let possible: Double
    }

    /// Keeps the subset Canvas would keep. See `dropPointed`.
    private static func drop(_ submissions: [Attempt], lowest: Int, highest: Int, never: Set<Int>) -> [Attempt] {
        guard lowest > 0 || highest > 0 else { return submissions }
        let cantDrop = submissions.filter { never.contains($0.id) }
        var droppable = submissions.filter { !never.contains($0.id) }
        guard !droppable.isEmpty else { return cantDrop }

        var dropLowest = lowest
        var dropHighest = highest
        if dropLowest >= droppable.count { dropLowest = droppable.count - 1 }
        if dropLowest + dropHighest >= droppable.count { dropHighest = 0 }

        let keepHighest = droppable.count - dropLowest
        let keepLowest = keepHighest - dropHighest
        droppable.sort { $0.id < $1.id }

        let kept: [Attempt]
        if (cantDrop + droppable).contains(where: { $0.possible > 0 }) {
            kept = dropPointed(droppable, cantDrop: cantDrop, keepHighest: keepHighest, keepLowest: keepLowest)
        } else {
            kept = dropUnpointed(droppable, keepHighest: keepHighest, keepLowest: keepLowest)
        }
        return kept + cantDrop
    }

    private static func dropUnpointed(_ submissions: [Attempt], keepHighest: Int, keepLowest: Int) -> [Attempt] {
        let sorted = submissions.sorted { $0.score < $1.score }
        return Array(sorted.suffix(keepHighest).prefix(keepLowest))
    }

    /// Canvas does not drop the lowest percentage when point values differ. Dropping a tiny zero
    /// can leave a worse grade than dropping a large middle score, so this searches for the subset
    /// that produces the best remaining grade (then the worst, when highest scores are dropped too).
    /// Ported from Canvas's grade calculator.
    private static func dropPointed(_ submissions: [Attempt], cantDrop: [Attempt], keepHighest: Int, keepLowest: Int) -> [Attempt] {
        let maxTotal = (submissions + cantDrop).map(\.possible).max() ?? 0
        let highest = keep(submissions, cantDrop: cantDrop, keep: keepHighest, maxTotal: maxTotal, best: true)
        return keep(highest, cantDrop: cantDrop, keep: keepLowest, maxTotal: maxTotal, best: false)
    }

    private static func keep(_ submissions: [Attempt], cantDrop: [Attempt], keep: Int, maxTotal: Double, best: Bool) -> [Attempt] {
        guard submissions.count > keep, keep > 0 else { return submissions }
        let pool = submissions + cantDrop
        let unpointed = pool.filter { $0.possible == 0 }
        let pointed = pool.filter { $0.possible > 0 }

        if pointed.isEmpty && !best {
            return Array(unpointed.sorted { $0.score < $1.score }.suffix(keep))
        }
        guard !pointed.isEmpty, maxTotal > 0 else { return submissions }

        let grades = pointed.map { $0.score / $0.possible }.sorted()
        var qHigh = estimateQHigh(pointed: pointed, unpointed: unpointed, grades: grades)
        var qLow = grades[0]
        var qMid = (qLow + qHigh) / 2
        var (gap, kept) = rated(qMid, submissions: submissions, cantDrop: cantDrop, keep: keep, best: best)
        let threshold = 1 / (2 * Double(keep) * maxTotal * maxTotal)
        var steps = 0
        while qHigh - qLow >= threshold && steps < 64 {
            steps += 1
            if gap < 0 {
                qHigh = qMid
            } else {
                qLow = qMid
            }
            qMid = (qLow + qHigh) / 2
            if qMid == qHigh || qMid == qLow { break }
            (gap, kept) = rated(qMid, submissions: submissions, cantDrop: cantDrop, keep: keep, best: best)
        }
        return kept
    }

    private static func estimateQHigh(pointed: [Attempt], unpointed: [Attempt], grades: [Double]) -> Double {
        guard !unpointed.isEmpty else { return grades.last ?? 0 }
        let possible = pointed.reduce(0) { $0 + $1.possible }
        guard possible > 0 else { return grades.last ?? 0 }
        let bestPointed = max(possible, pointed.reduce(0) { $0 + $1.score })
        let extra = unpointed.reduce(0) { $0 + $1.score }
        return (bestPointed + extra) / possible
    }

    /// `gap` is the sum of (score − q × possible) for the kept subset. The search walks q until the subset settles.
    private static func rated(_ q: Double, submissions: [Attempt], cantDrop: [Attempt], keep: Int, best: Bool) -> (Double, [Attempt]) {
        let ranked = submissions.map { (score: $0.score - q * $0.possible, item: $0) }.sorted { lhs, rhs in
            if lhs.score != rhs.score { return best ? lhs.score > rhs.score : lhs.score < rhs.score }
            return lhs.item.id < rhs.item.id
        }
        let kept = ranked.prefix(keep).map(\.item)
        let keptGap = ranked.prefix(keep).reduce(0) { $0 + $1.score }
        let fixedGap = cantDrop.reduce(0) { $0 + ($1.score - q * $1.possible) }
        return (keptGap + fixedGap, kept)
    }
}
