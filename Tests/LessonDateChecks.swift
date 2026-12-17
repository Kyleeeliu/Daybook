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

    let civ: [ModuleItemInput] = [
        ModuleItemInput(id: 1, moduleName: "Unit 4", title: "Day 29 Schedule -- Mon, Dec 7 (B, C)", type: "Page", pageURL: "day-29", htmlURL: "https://canvas.example/1", due: nil),
        ModuleItemInput(id: 2, moduleName: "Unit 4", title: "Antigone slides", type: "File", pageURL: nil, htmlURL: "https://canvas.example/2", due: nil),
        ModuleItemInput(id: 3, moduleName: "Unit 4", title: "Day 29 Homework -- due by beginning of class on Wed, Dec 9 (B, C)", type: "Assignment", pageURL: nil, htmlURL: nil, due: Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 9))),
    ]
    let civLessons = LessonPlan.lessons(courseId: 1, course: "Civilization", section: "C", items: civ, now: now)
    check("one civ lesson", civLessons.count == 1)
    check("civ on dec 7", civLessons.first.map { day($0.dates[0]) == (2026, 12, 7) } ?? false)
    check("slides attached", civLessons.first?.materials.count == 1)
    check("homework not a lesson", civLessons.allSatisfy { !$0.title.lowercased().contains("homework") })

    let due = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10))!
    let earlier = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 10))!
    let bio: [ModuleItemInput] = [
        ModuleItemInput(id: 10, moduleName: "Unit 4", title: "Day 27 Homework", type: "Assignment", pageURL: nil, htmlURL: nil, due: earlier),
        ModuleItemInput(id: 11, moduleName: "Unit 4", title: "Unit 4 | Day 28 | Intelligence and Problem Solving", type: "Page", pageURL: "day-28", htmlURL: nil, due: nil),
        ModuleItemInput(id: 12, moduleName: "Unit 4", title: "Unit 4 | Day 28 | Homework", type: "Assignment", pageURL: nil, htmlURL: nil, due: due),
    ]
    let bioLessons = LessonPlan.lessons(courseId: 2, course: "Biology", section: nil, items: bio, now: now)
    check("biology lesson undated", bioLessons.count == 1 && bioLessons[0].dates.isEmpty)
    let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7))!
    let meeting = ClassMeeting(courseId: 2, day: monday)
    check("shows on class day", LessonPlan.covers(bioLessons[0], on: monday, meetings: [meeting], calendarKnown: true))
    let sunday = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 6))!
    check("hides the day before class", !LessonPlan.covers(bioLessons[0], on: sunday, meetings: [meeting], calendarKnown: true))

    let plain = LessonText.plain("<p>Greek society</p><ul><li>Antigone</li></ul>")
    check("plain text", plain.contains("Greek society") && plain.contains("Antigone") && !plain.contains("<"))

    let page = """
    UNIT 4 2026-2027: DUTY -- HOW DO I DECIDE WHAT'S RIGHT?
    Unit 4: Duty: How do I decide what's right? Let's jump into Greek society and Antigone!
    """
    let scheduleTitle = "Day 29 (Unit 4, Day 1) Schedule -- Mon, Dec 7 (B, C)"
    check(
        "topic is the question",
        LessonText.topic(in: page, title: scheduleTitle) == "Unit 4: Duty: How do I decide what's right?"
    )

    let nine = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9))!
    let ten = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10))!
    let plan = LessonPlan.dayPlan(
        courses: [(id: 2, name: "Biology"), (id: 3, name: "Spanish"), (id: 1, name: "Civilization")],
        lessons: bioLessons + civLessons,
        meetings: [
            ClassMeeting(courseId: 2, day: monday, start: nine, end: ten),
            ClassMeeting(courseId: 3, day: monday, start: ten, end: ten.addingTimeInterval(3600)),
        ],
        on: monday,
        calendarKnown: true
    )
    check("three classes meet or have a page", plan.map(\.courseId) == [2, 3, 1])
    check("biology keeps its lesson", plan[0].lessons.count == 1)
    check("spanish has the meeting and no page", plan[1].lessons.isEmpty && plan[1].start == ten)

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
