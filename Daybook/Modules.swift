import Foundation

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
