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

/// How one class is turned into points for the GPA. Automatic follows Canvas: mastery only when no percent is posted.
enum ClassSource: String, Codable, CaseIterable, Identifiable {
    case automatic, mastery, percentage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .mastery: "Mastery"
        case .percentage: "Percentage"
        }
    }
}

/// Where a class's percent came from.
enum ScoreKind: Hashable {
    case posted, mastery, estimated, none
}

/// One row of a grading scheme: the letter, the lowest percent that earns it, and the GPA points.
struct SchemeBand: Hashable, Codable {
    var letter: String
    var minPercent: Double
    var points: Double
}

/// The table that turns a letter into GPA points. Percent cutoffs are used when Canvas sends no scale.
struct GradeScheme: Hashable, Codable {
    var bands: [SchemeBand]

    static let standard = GradeScheme(bands: [
        SchemeBand(letter: "A", minPercent: 94, points: 4.0),
        SchemeBand(letter: "A-", minPercent: 90, points: 3.7),
        SchemeBand(letter: "B+", minPercent: 87, points: 3.3),
        SchemeBand(letter: "B", minPercent: 84, points: 3.0),
        SchemeBand(letter: "B-", minPercent: 80, points: 2.7),
        SchemeBand(letter: "C+", minPercent: 77, points: 2.3),
        SchemeBand(letter: "C", minPercent: 74, points: 2.0),
        SchemeBand(letter: "C-", minPercent: 70, points: 1.7),
        SchemeBand(letter: "D+", minPercent: 67, points: 1.3),
        SchemeBand(letter: "D", minPercent: 64, points: 1.0),
        SchemeBand(letter: "D-", minPercent: 61, points: 0.7),
        SchemeBand(letter: "F", minPercent: 0, points: 0.0),
    ])

    var sorted: [SchemeBand] { bands.sorted { $0.minPercent == $1.minPercent ? $0.points > $1.points : $0.minPercent > $1.minPercent } }

    var isStandard: Bool { sorted == Self.standard.sorted }

    var asGradeBands: [GradeBand] {
        sorted.map { GradeBand(letter: $0.letter, minPercent: $0.minPercent) }
    }

    func points(forLetter letter: String) -> Double? {
        let key = Self.normalize(letter)
        if key == "A+", let match = bands.first(where: { Self.normalize($0.letter) == "A" }) {
            return match.points
        }
        return bands.first { Self.normalize($0.letter) == key }?.points
    }

    func points(forPercent percent: Double) -> Double? {
        let rounded = (percent * 100).rounded() / 100
        let ordered = sorted
        return (ordered.first { rounded >= $0.minPercent } ?? ordered.last)?.points
    }

    /// A table pasted or imported as text. Rows are `letter, minimum percent, points`, or `letter, points`.
    static func parse(_ text: String) -> GradeScheme? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("[") || trimmed.hasPrefix("{") {
            return parseJSON(trimmed)
        }
        var bands: [SchemeBand] = []
        for raw in trimmed.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line
                .split { $0 == "," || $0 == "\t" || $0 == ";" || $0.isWhitespace }
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard parts.count >= 2 else { continue }
            let head = parts[0].lowercased()
            if head == "letter" || head == "grade" || head == "points" || head == "gpa" { continue }
            let letter = normalize(parts[0])
            guard !letter.isEmpty, letter.contains(where: \.isLetter) else { continue }
            if parts.count >= 3, let minimum = number(parts[1]), let points = number(parts[2]) {
                bands.append(SchemeBand(letter: letter, minPercent: minimum, points: points))
            } else if let points = number(parts[1]) {
                let minimum = standard.bands.first { normalize($0.letter) == letter }?.minPercent ?? 0
                bands.append(SchemeBand(letter: letter, minPercent: minimum, points: points))
            }
        }
        return unique(bands)
    }

    static func normalize(_ letter: String) -> String {
        letter
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .trimmingCharacters(in: .whitespaces)
            .uppercased()
    }

    private static func unique(_ bands: [SchemeBand]) -> GradeScheme? {
        var seen: [String: SchemeBand] = [:]
        for band in bands {
            seen[normalize(band.letter)] = band
        }
        let rows = Array(seen.values)
        guard rows.count >= 2 else { return nil }
        return GradeScheme(bands: rows)
    }

    private static func number(_ raw: String) -> Double? {
        let cleaned = raw.filter { $0.isNumber || $0 == "." || $0 == "-" }
        return Double(cleaned)
    }

    private static func parseJSON(_ text: String) -> GradeScheme? {
        struct Row: Decodable {
            let letter: String
            let minPercent: Double
            let points: Double

            enum CodingKeys: String, CodingKey {
                case letter, grade, minPercent, min, minimum, points, gpa
            }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                if let value = try container.decodeIfPresent(String.self, forKey: .letter) {
                    letter = value
                } else {
                    letter = try container.decode(String.self, forKey: .grade)
                }
                if let value = try container.decodeIfPresent(Double.self, forKey: .minPercent) {
                    minPercent = value
                } else if let value = try container.decodeIfPresent(Double.self, forKey: .min) {
                    minPercent = value
                } else {
                    minPercent = try container.decodeIfPresent(Double.self, forKey: .minimum) ?? 0
                }
                if let value = try container.decodeIfPresent(Double.self, forKey: .points) {
                    points = value
                } else {
                    points = try container.decode(Double.self, forKey: .gpa)
                }
            }
        }
        struct Wrapped: Decodable { let bands: [Row] }
        guard let data = text.data(using: .utf8) else { return nil }
        let rows = (try? JSONDecoder().decode([Row].self, from: data))
            ?? (try? JSONDecoder().decode(Wrapped.self, from: data))?.bands
        guard let rows else { return nil }
        return unique(rows.map { SchemeBand(letter: GradeScheme.normalize($0.letter), minPercent: $0.minPercent, points: $0.points) })
    }
}

/// The points one class adds to the GPA, and the number shown for that class.
enum GradeDisplay {
    struct Shown: Hashable {
        var value: Double?
        /// "%" or empty.
        var suffix: String
        var caption: String
        /// 0–100, for the ring that already treats its input as a percent.
        var ring: Double?
        /// Two decimals for a 4-point number, one decimal for a percent.
        var precise: Bool
    }

    /// What actually produces the points. A mastery choice with no outcome scores falls back to the percentage.
    static func resolvedSource(for course: CourseGrade, source: ClassSource) -> ClassSource {
        switch source {
        case .mastery:
            return course.mastery == nil ? .percentage : .mastery
        case .percentage:
            return .percentage
        case .automatic:
            return course.scoreKind == .mastery ? .mastery : .percentage
        }
    }

    /// The Percentage or Mastery pill to show. A mastery choice stays selected even when the class has no outcomes yet.
    static func choice(stored: ClassSource, course: CourseGrade) -> ClassSource {
        switch stored {
        case .percentage: return .percentage
        case .mastery: return .mastery
        case .automatic: return course.scoreKind == .mastery ? .mastery : .percentage
        }
    }

    static func points(for course: CourseGrade, source: ClassSource, scheme: GradeScheme) -> Double? {
        switch resolvedSource(for: course, source: source) {
        case .mastery:
            guard let mastery = course.mastery else { return nil }
            return min(max(mastery, 0), 4)
        case .percentage, .automatic:
            guard let score = course.score else { return nil }
            if let letter = course.letter(using: scheme), let points = scheme.points(forLetter: letter) {
                return points
            }
            return scheme.points(forPercent: score)
        }
    }

    static func shown(course: CourseGrade, source: ClassSource, scheme: GradeScheme) -> Shown {
        let resolved = resolvedSource(for: course, source: source)
        let value = points(for: course, source: source, scheme: scheme)
        return Shown(
            value: value,
            suffix: "",
            caption: gpaCaption(course, stored: source, resolved: resolved, scheme: scheme),
            ring: value.map { $0 / 4 * 100 },
            precise: true
        )
    }

    static func text(_ shown: Shown) -> String {
        guard let value = shown.value else { return "—" }
        return shown.precise ? Format.gpa(value) : Format.number(value)
    }

    private static func gpaCaption(_ course: CourseGrade, stored: ClassSource, resolved: ClassSource, scheme: GradeScheme) -> String {
        if stored == .mastery && course.mastery == nil {
            return "No outcome scores, so the percentage is used"
        }
        if resolved == .mastery { return "Mastery of 4" }
        if course.score == nil { return "No grade posted yet" }
        if let letter = course.letter(using: scheme) {
            let mark = letter.replacingOccurrences(of: "-", with: "−")
            return course.scoreKind == .estimated ? "Percentage · estimated \(mark)" : "Percentage · \(mark)"
        }
        return course.scoreKind == .estimated ? "Percentage · estimated" : "Percentage"
    }
}

enum GradeSettings {
    private static let schemeKey = "gradeScheme"
    private static let sourcesKey = "classGradeSources"

    static var scheme: GradeScheme {
        get {
            guard let data = UserDefaults.standard.data(forKey: schemeKey),
                  let scheme = try? JSONDecoder().decode(GradeScheme.self, from: data),
                  scheme.bands.count >= 2
            else { return .standard }
            return scheme
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: schemeKey)
            }
        }
    }

    static var sources: [Int: ClassSource] {
        get {
            guard let raw = UserDefaults.standard.dictionary(forKey: sourcesKey) as? [String: String] else { return [:] }
            var result: [Int: ClassSource] = [:]
            for (key, value) in raw {
                if let id = Int(key), let source = ClassSource(rawValue: value) {
                    result[id] = source
                }
            }
            return result
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { (String($0.key), $0.value.rawValue) })
            UserDefaults.standard.set(raw, forKey: sourcesKey)
        }
    }
}
