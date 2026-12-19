import Foundation

func runLessonDateChecks() -> Int {
    var failed = 0
    func check(_ name: String, _ condition: Bool) {
        if condition { return }
        failed += 1
        fputs("FAIL \(name)\n", stderr)
    }
    var parts = DateComponents()
    parts.year = 2026
    parts.month = 12
    parts.day = 7
    let now = Calendar.current.date(from: parts)!
    func day(_ date: Date) -> (Int, Int, Int) {
        let calendar = Calendar.current
        return (calendar.component(.year, from: date), calendar.component(.month, from: date), calendar.component(.day, from: date))
    }

    let both = LessonDates.mentions(in: "Day 29 (Unit 4, Day 1) Schedule -- Mon, Dec 7 (B, C)", now: now)
    check("dec 7 found", both.count == 1 && day(both[0].date) == (2026, 12, 7))
    check("both sections", both.first?.sections == ["b", "c"])
    check("section c allowed", LessonDates.allows(sections: ["b", "c"], studentSection: "Period C"))
    check("section d excluded", !LessonDates.allows(sections: ["b", "c"], studentSection: "Period D"))

    let split = LessonDates.mentions(in: "Day 31 Schedule -- Fri, Dec 11 (B) / Mon, Dec 14 (C)", now: now)
    let forC = split.filter { LessonDates.allows(sections: $0.sections, studentSection: "C") }
    check("section c gets dec 14", forC.count == 1 && day(forC[0].date) == (2026, 12, 14))

    let numeric = LessonDates.mentions(in: "Unit 1 | Day 1 | 8/21 | Introduction", now: now)
    check("numeric month", numeric.contains { day($0.date) == (2026, 8, 21) })

    let january = LessonDates.mentions(in: "Tues, Jan 5 (B)", now: now)
    check("january is next year", january.count == 1 && day(january[0].date) == (2027, 1, 5))
    check("day number", LessonDates.dayNumber(in: "Unit 4 | Day 28 | Intelligence") == 28)

    let catalog = [
        CourseMatch.Course(id: 1, name: "Evolutionary Biology", code: "SC1100"),
        CourseMatch.Course(id: 2, name: "Integrated Math II", code: "MA1200"),
        CourseMatch.Course(id: 3, name: "Foundations of Civilization", code: "HM1000"),
        CourseMatch.Course(id: 4, name: "Marine Biology", code: "SC1400"),
    ]
    check("course code matches", CourseMatch.match(title: "SC1100 Lab", courses: catalog)?.id == 1)
    check("short name matches one class", CourseMatch.match(title: "Math", courses: catalog)?.id == 2)
    check("shared word is not a guess", CourseMatch.match(title: "Biology", courses: catalog) == nil)
    check("full name still matches", CourseMatch.match(title: "Evolutionary Biology", courses: catalog)?.id == 1)

    let today = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 15))!
    let dated = [
        CourseModule(id: 1, name: "Unit 1", items: [
            CourseModuleItem(id: 1, title: "Day 1 | Mon, Dec 7", type: "Page", indent: 0, url: nil),
        ]),
        CourseModule(id: 2, name: "Unit 2", items: [
            CourseModuleItem(id: 2, title: "Day 2 | Wed, Dec 16", type: "Page", indent: 0, url: nil),
        ]),
    ]
    check("nearest dated module", ModuleFocus.module(in: dated, on: today, now: now)?.id == 2)
    let undated = [
        CourseModule(id: 3, name: "Intro", items: [
            CourseModuleItem(id: 3, title: "Welcome", type: "Page", indent: 0, url: nil),
        ]),
        CourseModule(id: 4, name: "Unit 2", items: [
            CourseModuleItem(id: 4, title: "Notes", type: "Page", indent: 0, url: nil),
        ]),
    ]
    check("undated opens the last module", ModuleFocus.module(in: undated, on: today, now: now)?.id == 4)

    return failed
}
