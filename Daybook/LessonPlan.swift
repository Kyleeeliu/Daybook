import Foundation

/// One file, reading, or link posted under a class day.
struct LessonMaterial: Identifiable, Hashable {
    let id: String
    let title: String
    let url: URL?
}

/// What a class is covering. `dates` come from the title ("Mon, Dec 7"). When a teacher
/// leaves the date off, `homeworkDue` is the next related homework, and the lesson is
/// shown on the class meetings before that work is due.
struct ClassLesson: Identifiable, Hashable {
    let id: String
    let courseId: Int
    let course: String
    let title: String
    let moduleName: String
    let dates: [Date]
    let homeworkDue: Date?
    let previousHomeworkDue: Date?
    /// Canvas page slug, when the lesson is a page. Nil for files and assignments.
    let pageURL: String?
    let url: URL?
    let materials: [LessonMaterial]
}

/// A class meeting from the device calendar, used to place lessons that have no date in the title.
struct ClassMeeting: Hashable {
    let courseId: Int
    let day: Date
    var start: Date? = nil
    var end: Date? = nil
}

/// One class on a chosen day: the meeting if the calendar has one, and the lesson pages that belong to it.
struct DayClass: Identifiable, Hashable {
    let courseId: Int
    let course: String
    let start: Date?
    let end: Date?
    let lessons: [ClassLesson]

    var id: Int { courseId }
}

/// One Canvas course, with its modules in the order the teacher published them.
struct CourseOutline: Identifiable, Hashable {
    let courseId: Int
    let course: String
    let modules: [CourseModule]

    var id: Int { courseId }

    var itemCount: Int {
        modules.reduce(0) { $0 + $1.items.filter { $0.type != "SubHeader" }.count }
    }
}

struct CourseModule: Identifiable, Hashable {
    let id: Int
    let name: String
    let items: [CourseModuleItem]
}

struct CourseModuleItem: Identifiable, Hashable {
    let id: Int
    let title: String
    let type: String
    let indent: Int
    let url: URL?
}

/// Which module to open first. Prefers an item dated nearest today. With no dates, opens the last module that has items.
enum ModuleFocus {
    static func module(in modules: [CourseModule], on day: Date = Date(), now: Date = Date()) -> CourseModule? {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: day)
        var bestId: Int?
        var bestDistance = Int.max
        var bestIsFuture = false
        for module in modules {
            for item in module.items where item.type != "SubHeader" {
                for mention in LessonDates.mentions(in: item.title, now: now) {
                    let date = calendar.startOfDay(for: mention.date)
                    let delta = calendar.dateComponents([.day], from: day, to: date).day ?? 0
                    let distance = abs(delta)
                    let isFuture = delta >= 0
                    let closer = distance < bestDistance
                    let sameDayPreferFuture = distance == bestDistance && isFuture && !bestIsFuture
                    guard closer || sameDayPreferFuture else { continue }
                    bestDistance = distance
                    bestIsFuture = isFuture
                    bestId = module.id
                }
            }
        }
        if let bestId, let match = modules.first(where: { $0.id == bestId }) { return match }
        return modules.last { $0.items.contains { $0.type != "SubHeader" } }
    }
}

/// A module item before it is turned into a lesson.
struct ModuleItemInput: Hashable {
    let id: Int
    let moduleName: String
    let title: String
    let type: String
    let pageURL: String?
    let htmlURL: String?
    let due: Date?
}

enum LessonPlan {
    static func lessons(courseId: Int, course: String, section: String?, items: [ModuleItemInput], now: Date = Date()) -> [ClassLesson] {
        var built: [ClassLesson] = []
        var materials: [LessonMaterial] = []

        func close() {
            guard !built.isEmpty else {
                materials = []
                return
            }
            let index = built.count - 1
            built[index] = built[index].with(materials: materials)
            materials = []
        }

        for (index, item) in items.enumerated() {
            if item.type == "SubHeader" { continue }
            let title = cleaned(item.title)
            if title.isEmpty { continue }
            if isHomework(title) { continue }

            let mentioned = LessonDates.mentions(in: title, now: now)
            let kept = mentioned.filter { LessonDates.allows(sections: $0.sections, studentSection: section) }
            if !mentioned.isEmpty && kept.isEmpty { continue }

            let dates = uniqueDays(kept.map(\.date))
            let dayNumber = LessonDates.dayNumber(in: title)
            let isLesson = !dates.isEmpty || (dayNumber != nil && lessonTypes.contains(item.type))
            if !isLesson {
                if !built.isEmpty, let url = item.htmlURL.flatMap(URL.init(string:)) {
                    materials.append(LessonMaterial(id: "\(courseId)-\(item.id)", title: title, url: url))
                } else if !built.isEmpty {
                    materials.append(LessonMaterial(id: "\(courseId)-\(item.id)", title: title, url: nil))
                }
                continue
            }

            close()
            let due = nextHomeworkDue(in: items, after: index, dayNumber: dayNumber)
            let previous = previousHomeworkDue(in: items, before: index)
            built.append(
                ClassLesson(
                    id: "\(courseId)-\(item.id)",
                    courseId: courseId,
                    course: course,
                    title: title,
                    moduleName: item.moduleName,
                    dates: dates,
                    homeworkDue: due,
                    previousHomeworkDue: previous,
                    pageURL: item.type == "Page" ? item.pageURL : nil,
                    url: item.htmlURL.flatMap(URL.init(string:)),
                    materials: []
                )
            )
        }
        close()
        return built
    }

    /// A dated lesson shows on those days. An undated one shows on the days that class meets
    /// after the previous homework and through the day the next homework is due. With no
    /// calendar, it shows on the homework's due date.
    static func covers(_ lesson: ClassLesson, on day: Date, meetings: [ClassMeeting], calendarKnown: Bool, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: day)
        if lesson.dates.contains(where: { calendar.isDate($0, inSameDayAs: day) }) { return true }
        if !lesson.dates.isEmpty { return false }
        guard let due = lesson.homeworkDue else { return false }
        let dueDay = calendar.startOfDay(for: due)
        if let previous = lesson.previousHomeworkDue, day <= calendar.startOfDay(for: previous) { return false }
        if day > dueDay { return false }

        let inWindow = meetings.filter { meeting in
            guard meeting.courseId == lesson.courseId else { return false }
            if let previous = lesson.previousHomeworkDue, meeting.day <= calendar.startOfDay(for: previous) { return false }
            return meeting.day <= dueDay
        }
        if calendarKnown, !inWindow.isEmpty {
            return inWindow.contains { calendar.isDate($0.day, inSameDayAs: day) }
        }
        return calendar.isDate(dueDay, inSameDayAs: day)
    }

    /// Every class that meets, plus any lesson whose page names this day. A meeting with no page still appears.
    static func dayPlan(
        courses: [(id: Int, name: String)],
        lessons: [ClassLesson],
        meetings: [ClassMeeting],
        on day: Date,
        calendarKnown: Bool,
        calendar: Calendar = .current
    ) -> [DayClass] {
        let day = calendar.startOfDay(for: day)
        let visible = lessons.filter { covers($0, on: day, meetings: meetings, calendarKnown: calendarKnown, calendar: calendar) }
        var times: [Int: (start: Date, end: Date)] = [:]
        for meeting in meetings where calendar.isDate(meeting.day, inSameDayAs: day) {
            guard let start = meeting.start else { continue }
            let end = meeting.end ?? start
            if let existing = times[meeting.courseId] {
                times[meeting.courseId] = (min(existing.start, start), max(existing.end, end))
            } else {
                times[meeting.courseId] = (start, end)
            }
        }
        var lessonsByCourse: [Int: [ClassLesson]] = [:]
        for lesson in visible {
            lessonsByCourse[lesson.courseId, default: []].append(lesson)
        }
        let names = Dictionary(uniqueKeysWithValues: courses.map { ($0.id, $0.name) })
        let order = Dictionary(uniqueKeysWithValues: courses.enumerated().map { ($1.id, $0) })
        let ids = Set(times.keys).union(lessonsByCourse.keys)
        return ids.map { id in
            DayClass(
                courseId: id,
                course: names[id] ?? visible.first { $0.courseId == id }?.course ?? "Class",
                start: times[id]?.start,
                end: times[id]?.end,
                lessons: lessonsByCourse[id] ?? []
            )
        }
        .sorted { lhs, rhs in
            switch (lhs.start, rhs.start) {
            case let (left?, right?) where left != right:
                return left < right
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                return (order[lhs.courseId] ?? 999) < (order[rhs.courseId] ?? 999)
            }
        }
    }

    private static let lessonTypes: Set<String> = ["Page", "Assignment", "Discussion", "Quiz"]

    private static func isHomework(_ title: String) -> Bool {
        let text = title.lowercased()
        if text.contains("homework") { return true }
        return text.contains("due by") || text.contains("due at") || text.contains("due on") || text.contains("due before")
    }

    private static func nextHomeworkDue(in items: [ModuleItemInput], after index: Int, dayNumber: Int?) -> Date? {
        var fallback: Date?
        for item in items.dropFirst(index + 1) {
            guard isHomework(item.title) else { continue }
            if let dayNumber, LessonDates.dayNumber(in: item.title) == dayNumber {
                return item.due ?? fallback
            }
            if fallback == nil { fallback = item.due }
            if dayNumber == nil, let due = item.due { return due }
        }
        return fallback
    }

    private static func previousHomeworkDue(in items: [ModuleItemInput], before index: Int) -> Date? {
        for item in items[..<index].reversed() where isHomework(item.title) {
            if let due = item.due { return due }
        }
        return nil
    }

    private static func uniqueDays(_ dates: [Date]) -> [Date] {
        var seen: [Date] = []
        let calendar = Calendar.current
        for date in dates.sorted() {
            if seen.contains(where: { calendar.isDate($0, inSameDayAs: date) }) { continue }
            seen.append(calendar.startOfDay(for: date))
        }
        return seen
    }

    private static func cleaned(_ title: String) -> String {
        title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

private extension ClassLesson {
    func with(materials: [LessonMaterial]) -> ClassLesson {
        ClassLesson(
            id: id,
            courseId: courseId,
            course: course,
            title: title,
            moduleName: moduleName,
            dates: dates,
            homeworkDue: homeworkDue,
            previousHomeworkDue: previousHomeworkDue,
            pageURL: pageURL,
            url: url,
            materials: materials
        )
    }
}

enum LessonDates {
    struct Mention: Hashable {
        let date: Date
        /// Empty means every section.
        let sections: [String]
    }

    static func mentions(in title: String, now: Date = Date()) -> [Mention] {
        let calendar = Calendar.current
        let school = schoolYears(now: now, calendar: calendar)
        var found: [Mention] = []

        if let expression = try? NSRegularExpression(pattern: monthPattern, options: [.caseInsensitive]) {
            let range = NSRange(title.startIndex..., in: title)
            for match in expression.matches(in: title, range: range) {
                guard let monthRange = Range(match.range(at: 1), in: title),
                      let dayRange = Range(match.range(at: 2), in: title),
                      let month = monthNumber(String(title[monthRange])),
                      let day = Int(title[dayRange]),
                      let date = date(year: school.year(for: month), month: month, day: day, calendar: calendar)
                else { continue }
                let note = match.range(at: 3).location == NSNotFound ? nil : Range(match.range(at: 3), in: title).map { String(title[$0]) }
                found.append(Mention(date: date, sections: sectionTokens(note)))
            }
        }

        if let expression = try? NSRegularExpression(pattern: #"(?<!\d)(\d{1,2})[/-](\d{1,2})(?!\d)"#) {
            let range = NSRange(title.startIndex..., in: title)
            for match in expression.matches(in: title, range: range) {
                guard let monthRange = Range(match.range(at: 1), in: title),
                      let dayRange = Range(match.range(at: 2), in: title),
                      let month = Int(title[monthRange]),
                      let day = Int(title[dayRange]),
                      (1...12).contains(month),
                      let date = date(year: school.year(for: month), month: month, day: day, calendar: calendar)
                else { continue }
                found.append(Mention(date: date, sections: []))
            }
        }
        return found
    }

    static func dayNumber(in title: String) -> Int? {
        guard let expression = try? NSRegularExpression(pattern: #"(?i)\bday\s*(\d+)\b"#) else { return nil }
        let range = NSRange(title.startIndex..., in: title)
        guard let match = expression.firstMatch(in: title, range: range),
              let numberRange = Range(match.range(at: 1), in: title)
        else { return nil }
        return Int(title[numberRange])
    }

    static func allows(sections: [String], studentSection: String?) -> Bool {
        if sections.isEmpty { return true }
        guard let studentSection, !studentSection.isEmpty else { return true }
        let words = studentSection.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return sections.contains { token in words.contains(token) }
    }

    private static let monthPattern = #"(?i)\b(?:(?:mon|tue(?:s)?|wed(?:nes)?|thu(?:r(?:s)?)?|fri|sat(?:ur)?|sun)[a-z]*\.?,?\s+)?(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b(?:\s*\(([^)]{1,48})\))?"#

    private struct SchoolYear {
        let fall: Int
        let spring: Int
        func year(for month: Int) -> Int { month >= 8 ? fall : spring }
    }

    private static func schoolYears(now: Date, calendar: Calendar) -> SchoolYear {
        let month = calendar.component(.month, from: now)
        let year = calendar.component(.year, from: now)
        let fall = month >= 8 ? year : year - 1
        return SchoolYear(fall: fall, spring: fall + 1)
    }

    private static func date(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        var parts = DateComponents()
        parts.year = year
        parts.month = month
        parts.day = day
        return calendar.date(from: parts)
    }

    private static func monthNumber(_ raw: String) -> Int? {
        switch raw.lowercased().prefix(3) {
        case "jan": 1
        case "feb": 2
        case "mar": 3
        case "apr": 4
        case "may": 5
        case "jun": 6
        case "jul": 7
        case "aug": 8
        case "sep": 9
        case "oct": 10
        case "nov": 11
        case "dec": 12
        default: nil
        }
    }

    private static func sectionTokens(_ note: String?) -> [String] {
        guard let note else { return [] }
        return note.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { !$0.isEmpty }
    }
}

enum LessonText {
    static func plain(_ html: String) -> String {
        var text = html
        let breaks: [(String, String)] = [
            (#"(?i)<br\s*/?>"#, "\n"),
            (#"(?i)</p>"#, "\n"),
            (#"(?i)</div>"#, "\n"),
            (#"(?i)</h[1-6]>"#, "\n"),
            (#"(?i)<li[^>]*>"#, "\n• "),
            (#"(?i)<[^>]+>"#, ""),
        ]
        for (pattern, replacement) in breaks {
            text = text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        let named = [
            "&nbsp;": " ", "&amp;": "&", "&quot;": "\"", "&#39;": "'", "&apos;": "'",
            "&lt;": "<", "&gt;": ">", "&rsquo;": "’", "&lsquo;": "‘", "&rdquo;": "”",
            "&ldquo;": "“", "&ndash;": "–", "&mdash;": "—",
        ]
        for (entity, symbol) in named {
            text = text.replacingOccurrences(of: entity, with: symbol, options: .caseInsensitive)
        }
        text = decodeNumericEntities(text)
        while text.contains("\n\n\n") { text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        let lines = text
            .components(separatedBy: "\n")
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { line in
                let marker = line.trimmingCharacters(in: .whitespaces)
                return marker != "•" && marker != "·"
            }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The sentence a card should lead with. Nil when the page text is no clearer than its file name.
    static func topic(in plain: String, title: String) -> String? {
        let titleFold = title.lowercased()
        let lines = plain
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { line in
                let fold = line.lowercased()
                return !fold.isEmpty && fold != titleFold && !titleFold.contains(fold)
            }
        guard let line = lines.first(where: { $0.contains(where: \.isLowercase) && $0.count >= 12 }) ?? lines.first else {
            return nil
        }
        let sentence = firstSentence(line)
        guard sentence.lowercased() != titleFold else { return nil }
        return sentence
    }

    /// Page text with the topic sentence removed, so the card does not repeat its headline.
    static func body(in plain: String, dropping topic: String?) -> String {
        guard let topic, !topic.isEmpty, let range = plain.range(of: topic) else { return plain }
        var text = plain
        text.removeSubrange(range)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func firstSentence(_ line: String) -> String {
        if let question = line.firstIndex(of: "?"), line.distance(from: line.startIndex, to: question) >= 12 {
            let end = line.index(after: question)
            if line.distance(from: line.startIndex, to: question) <= 140 {
                return String(line[..<end])
            }
        }
        guard line.count > 140 else { return line }
        let cut = line.index(line.startIndex, offsetBy: 110)
        let boundary = line[..<cut].lastIndex(of: " ") ?? cut
        return line[..<boundary].trimmingCharacters(in: .whitespaces) + "…"
    }

    private static func decodeNumericEntities(_ text: String) -> String {
        guard let expression = try? NSRegularExpression(pattern: #"&#(\d+);"#) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        var result = text
        for match in expression.matches(in: text, range: range).reversed() {
            guard let whole = Range(match.range, in: result),
                  let codeRange = Range(match.range(at: 1), in: result),
                  let code = Int(result[codeRange]),
                  let scalar = UnicodeScalar(code)
            else { continue }
            result.replaceSubrange(whole, with: String(Character(scalar)))
        }
        return result
    }
}

/// Matches a calendar event title to a class. A tie returns nil so the wrong class is not shown.
enum CourseMatch {
    struct Course: Hashable {
        let id: Int
        let name: String
        let code: String
    }

    static func match(title: String, courses: [Course]) -> Course? {
        let folded = title.lowercased()
        let tokens = words(folded)
        guard folded.count >= 3, !tokens.isEmpty else { return nil }
        var bestCourse: Course?
        var bestScore = 0
        var tied = false
        for course in courses {
            let value = score(title: folded, tokens: tokens, course: course)
            guard value > 0 else { continue }
            if bestCourse != nil, value == bestScore {
                tied = true
            } else if value > bestScore {
                bestCourse = course
                bestScore = value
                tied = false
            }
        }
        guard let bestCourse, !tied else { return nil }
        return bestCourse
    }

    private static let stop: Set<String> = [
        "integrated", "freshman", "foundations", "introduction", "honors", "advanced", "period", "class", "block",
    ]

    private static func score(title: String, tokens: Set<String>, course: Course) -> Int {
        let name = course.name.lowercased()
        let nameWords = words(name).filter { $0.count >= 4 && !stop.contains($0) }
        var score = 0
        for word in nameWords where tokens.contains(word) {
            score += word.count
        }
        for token in tokens where token.count >= 3 {
            let prefixed = nameWords.filter { $0.hasPrefix(token) && $0.count >= token.count + 2 }
            if prefixed.count == 1, let word = prefixed.first, !tokens.contains(word) {
                score += min(word.count, token.count)
            }
        }
        let code = words(course.code.lowercased()).filter { $0.count >= 4 }
        if code.contains(where: { tokens.contains($0) || title.replacingOccurrences(of: " ", with: "").contains($0) }) {
            score += 20
        }
        if title.count >= 4, name.contains(title) {
            score += 8
        }
        if name.count >= 4, title.contains(name) {
            score += 15
        }
        return score
    }

    private static func words(_ text: String) -> Set<String> {
        Set(text.split { !$0.isLetter && !$0.isNumber }.map { String($0) })
    }
}
