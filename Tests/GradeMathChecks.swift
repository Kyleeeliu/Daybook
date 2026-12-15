import Foundation

private var failures = 0

private func check(_ name: String, _ condition: @autoclosure () -> Bool, _ detail: String = "") {
    if condition() { return }
    failures += 1
    fputs("FAIL \(name) \(detail)\n", stderr)
}

private func near(_ name: String, _ value: Double?, _ expected: Double) {
    guard let value else {
        check(name, false, "nil, want \(expected)")
        return
    }
    check(name, abs(value - expected) < 0.001, "got \(value), want \(expected)")
}

private func work(_ id: Int, _ score: Double?, of possible: Double, excluded: Bool = false) -> GradeWork {
    GradeWork(id: id, pointsPossible: possible, score: score, excluded: excluded)
}

private func group(
    _ id: Int,
    _ name: String,
    weight: Double = 0,
    dropLowest: Int = 0,
    dropHighest: Int = 0,
    neverDrop: Set<Int> = [],
    _ assignments: [GradeWork]
) -> GradeGroup {
    GradeGroup(
        id: id,
        name: name,
        weight: weight,
        dropLowest: dropLowest,
        dropHighest: dropHighest,
        neverDrop: neverDrop,
        assignments: assignments
    )
}

private func total(_ applyWeights: Bool, _ groups: GradeGroup...) -> GradeBreakdown {
    GradeMath.score(GradeCourse(applyWeights: applyWeights, groups: groups))
}

@main
private struct GradeMathChecks {
    static func main() {
        run()
        failures += runLessonDateChecks()
        if failures > 0 {
            fputs("\(failures) failed\n", stderr)
            exit(1)
        }
        fputs("ok\n", stdout)
    }
}

private func run() {
// Equal points, no weights: 8/10 + 20/20 = 28/30.
let plain = total(false, group(1, "All", [
    work(1, 8, of: 10),
    work(2, 20, of: 20),
]))
near("plain percent", plain.percent, 93.33)
near("plain earned", plain.earned, 28)
near("plain possible", plain.possible, 30)

// Weights 60/40, both graded.
let weighted = total(
    true,
    group(1, "Tests", weight: 60, [work(1, 18, of: 20)]),
    group(2, "Homework", weight: 40, [work(2, 10, of: 10)])
)
near("weighted percent", weighted.percent, 94)
near("tests group", weighted.groups[0].percent, 90)
near("homework group", weighted.groups[1].percent, 100)

// Only the 60% group is graded, so its percent stands in for the course.
let partial = total(
    true,
    group(1, "Tests", weight: 60, [work(1, 18, of: 20)]),
    group(2, "Homework", weight: 40, [work(2, nil, of: 10)])
)
near("partial weight", partial.percent, 90)
check("ungraded group empty", partial.groups[1].percent == nil)

// Weights are ignored when the course totals points. 10/10 and 0/10 is 50, not 90.
let unweighted = total(
    false,
    group(1, "Tests", weight: 90, [work(1, 10, of: 10)]),
    group(2, "Homework", weight: 10, [work(2, 0, of: 10)])
)
near("points ignore weight", unweighted.percent, 50)

// Drop the lowest of three equal quizzes.
let dropped = total(false, group(1, "Quizzes", dropLowest: 1, [
    work(1, 10, of: 10),
    work(2, 5, of: 10),
    work(3, 8, of: 10),
]))
near("drop lowest", dropped.percent, 90)
check("one dropped", dropped.groups[0].dropped == 1)

// Dropping the lowest percentage is the wrong choice here: the large 50% hurts more than the tiny zero.
let tricky = total(false, group(1, "Mixed", dropLowest: 1, [
    work(1, 0, of: 10),
    work(2, 50, of: 50),
    work(3, 50, of: 100),
]))
near("drop the large middle score", tricky.percent, 83.33)
near("kept earned", tricky.earned, 50)
near("kept possible", tricky.possible, 60)

// A single graded assignment is never dropped, even if the rule says to drop several.
let only = total(false, group(1, "Quiz", dropLowest: 5, [work(1, 5, of: 10)]))
near("keep the last score", only.percent, 50)
check("nothing dropped", only.groups[0].dropped == 0)

// Rules that would drop every score keep the lowest-drops and give up the highest-drops.
let crowded = total(false, group(1, "Set", dropLowest: 2, dropHighest: 2, [
    work(1, 1, of: 4),
    work(2, 2, of: 4),
    work(3, 3, of: 4),
    work(4, 4, of: 4),
]))
near("drop lowest wins a tie of rules", crowded.percent, 87.5)

// Equal points: drop one lowest and one highest.
let both = total(false, group(1, "Set", dropLowest: 1, dropHighest: 1, [
    work(1, 1, of: 5),
    work(2, 2, of: 5),
    work(3, 3, of: 5),
    work(4, 4, of: 5),
    work(5, 5, of: 5),
]))
near("drop both ends", both.percent, 60)
check("two dropped", both.groups[0].dropped == 2)

// Never-drop keeps the zero, so the drop comes from a perfect score.
let pinned = total(false, group(1, "Set", dropLowest: 1, neverDrop: [1], [
    work(1, 0, of: 10),
    work(2, 10, of: 10),
    work(3, 10, of: 10),
]))
near("never drop", pinned.percent, 50)
check("still dropped one", pinned.groups[0].dropped == 1)

// Excused, omitted, and ungraded work does not count.
let skipped = total(false, group(1, "Set", [
    work(1, 0, of: 10, excluded: true),
    work(2, 0, of: 10, excluded: true),
    work(3, nil, of: 10),
    work(4, 10, of: 10),
    work(5, 8, of: 10),
]))
near("ignored work", skipped.percent, 90)
check("ignored is not dropped", skipped.groups[0].dropped == 0)

// A zero-point score is extra credit, and a drop still removes the real zero.
let extra = total(false, group(1, "Set", dropLowest: 1, [
    work(1, 0, of: 10),
    work(2, 5, of: 0),
    work(3, 10, of: 10),
]))
near("extra credit", extra.percent, 150)
near("extra earned", extra.earned, 15)
near("extra possible", extra.possible, 10)

// Weights that sum past 100 are not scaled back down.
let heavy = total(
    true,
    group(1, "A", weight: 60, [work(1, 10, of: 10)]),
    group(2, "B", weight: 60, [work(2, 10, of: 10)])
)
near("weights over 100", heavy.percent, 120)

// Nothing graded.
let empty = total(true, group(1, "Tests", weight: 100, [work(1, nil, of: 10)]))
check("empty percent", empty.percent == nil)
check("empty possible", empty.possible == 0)

// Posted score wins over an outcome average and over the group total.
let posted = GradeChoice.resolve(posted: 94.79, masteryAverage: 3.2, breakdown: plain)
near("posted score", posted.score, 94.79)
check("posted clears mastery", posted.mastery == nil)
check("posted is not an estimate", posted.estimated == false)
check("posted keeps the breakdown", posted.breakdown != nil)

// No posted score, but outcomes exist: mastery, and the groups are not the grade.
let mastery = GradeChoice.resolve(posted: nil, masteryAverage: 3.4, breakdown: plain)
near("mastery percent", mastery.score, 85)
near("mastery average", mastery.mastery, 3.4)
check("mastery is not an estimate", mastery.estimated == false)
check("mastery hides groups", mastery.breakdown == nil)
check("uses mastery", GradeChoice.usesMastery(posted: nil, masteryAverage: 3.4))
check("posted is not mastery", !GradeChoice.usesMastery(posted: 90, masteryAverage: 3.4))

// Groups fill in only when Canvas posted nothing and the class is not mastery.
let estimate = GradeChoice.resolve(posted: nil, masteryAverage: nil, breakdown: plain)
near("estimate score", estimate.score, 93.33)
check("estimate flag", estimate.estimated)
check("no grade at all", GradeChoice.resolve(posted: nil, masteryAverage: nil, breakdown: empty).score == nil)

near("standard A", GradeScheme.standard.points(forPercent: 94), 4)
near("standard A-", GradeScheme.standard.points(forPercent: 90), 3.7)
let custom = GradeScheme.parse("A, 93, 4.0\nA-, 90, 3.67\nF, 0, 0")
near("imported A-", custom?.points(forLetter: "A−") ?? nil, 3.67)
check("two columns keep the cutoff", GradeScheme.parse("B+ 3.5\nF 0")?.points(forPercent: 87) == 3.5)
check("junk is rejected", GradeScheme.parse("hello") == nil)

let percentClass = CourseGrade(
    id: 1, name: "Biology", teacher: nil, code: "",
    score: 91, grade: "A-", mastery: 3.2, estimated: false, scoreKind: .posted,
    pointsEarned: nil, pointsPossible: nil, scale: [], breakdown: nil
)
near("percent class uses the scheme", GradeDisplay.points(for: percentClass, source: .automatic, scheme: custom ?? .standard), 3.67)
near("mastery override uses outcomes", GradeDisplay.points(for: percentClass, source: .mastery, scheme: .standard), 3.2)
check("mastery choice stays selected", GradeDisplay.choice(stored: .mastery, course: percentClass) == .mastery)
let letterOnly = CourseGrade(
    id: 3, name: "Math", teacher: nil, code: "",
    score: 94, grade: "A", mastery: nil, estimated: false, scoreKind: .posted,
    pointsEarned: nil, pointsPossible: nil, scale: [], breakdown: nil
)
near("missing outcomes fall back to the letter", GradeDisplay.points(for: letterOnly, source: .mastery, scheme: .standard), 4)
let mixed = [
    GradeDisplay.points(for: letterOnly, source: .percentage, scheme: .standard),
    GradeDisplay.points(for: percentClass, source: .mastery, scheme: .standard),
].compactMap { $0 }
near("mixed classes average into one gpa", mixed.reduce(0, +) / Double(mixed.count), 3.6)
let outcomes = CourseGrade(
    id: 2, name: "Seminar", teacher: nil, code: "",
    score: 85, grade: nil, mastery: 3.4, estimated: false, scoreKind: .mastery,
    pointsEarned: nil, pointsPossible: nil, scale: [], breakdown: nil
)
near("automatic mastery", GradeDisplay.points(for: outcomes, source: .automatic, scheme: .standard), 3.4)

let now = Date()
let soon = Calendar.current.date(byAdding: .day, value: 2, to: now) ?? now
let biology = HomeworkItem(
    id: "bio", title: "Lab report", courseId: 1, course: "Biology", due: soon,
    points: 10, missing: true, url: nil, plannableType: "assignment", plannableId: 9,
    overrideId: nil, done: false
)
let math = HomeworkItem(
    id: "math", title: "Problem set", courseId: 2, course: "Math", due: now,
    points: nil, missing: false, url: nil, plannableType: "assignment", plannableId: 8,
    overrideId: nil, done: false
)
var finished = biology
finished.done = true
check("search matches the class", HomeworkList.includes(biology, filter: .all, courseId: nil, query: "bio", now: now))
check("search skips another class", !HomeworkList.includes(math, filter: .all, courseId: nil, query: "bio", now: now))
check("missing stays in this week", HomeworkList.includes(biology, filter: .week, courseId: nil, query: "", now: now))
check("done is out of all", !HomeworkList.includes(finished, filter: .all, courseId: nil, query: "", now: now))
check("done is in done", HomeworkList.includes(finished, filter: .done, courseId: nil, query: "", now: now))
check("course filter", !HomeworkList.includes(biology, filter: .all, courseId: 2, query: "", now: now))
check("today matches the due day", HomeworkList.includes(math, filter: .today, courseId: nil, query: "", now: now))
}
