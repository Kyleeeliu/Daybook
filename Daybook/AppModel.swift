import EventKit
import Foundation
import SwiftUI

@MainActor
@Observable
final class AppModel {
    var tokenDraft = ""
    var hostDraft = CanvasHost.saved ?? ""
    var connected = false
    var userName: String?
    var courses: [CourseGrade] = []
    var homework: [HomeworkItem] = []
    var lessons: [ClassLesson] = []
    var lessonNotes: [String: String] = [:]
    var events: [ScheduleEvent] = []
    var loading = false
    var error: String?
    var lastUpdated: Date?
    var calendarAccess: CalendarAccess = .unknown
    var gradeScheme = GradeSettings.scheme {
        didSet { GradeSettings.scheme = gradeScheme }
    }
    var classSources = GradeSettings.sources {
        didSet { GradeSettings.sources = classSources }
    }

    private var courseOrder: [Int: Int] = [:]
    private let store = EKEventStore()
    private var token = ""
    private var host = ""

    var firstName: String? {
        userName?.split(separator: " ").first.map(String.init)
    }

    var missingCount: Int {
        homework.filter(\.missing).count
    }

    var nextEvent: ScheduleEvent? {
        let now = Date()
        return events.first { !$0.isAllDay && $0.end > now }
    }

    func bootstrap() {
        guard let saved = Keychain.loadToken(), let savedHost = CanvasHost.saved else { return }
        token = saved
        host = savedHost
        tokenDraft = saved
        connected = true
        Task { await refresh() }
    }

    func connect() async {
        guard let chosenHost = CanvasHost.normalize(hostDraft) else {
            error = "Enter your school's Canvas address, like yourschool.instructure.com."
            return
        }
        let trimmed = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = "Paste the Canvas token first."
            return
        }
        token = trimmed
        host = chosenHost
        loading = true
        error = nil
        do {
            let result = try await CanvasClient(token: trimmed, host: chosenHost).load()
            Keychain.saveToken(trimmed)
            CanvasHost.save(chosenHost)
            hostDraft = chosenHost
            apply(result)
            loading = false
            connected = true
            await loadCalendar()
        } catch {
            loading = false
            token = ""
            host = ""
            self.error = error.localizedDescription
        }
    }

    func disconnect() {
        Keychain.deleteToken()
        token = ""
        host = ""
        tokenDraft = ""
        connected = false
        userName = nil
        courses = []
        homework = []
        lessons = []
        lessonNotes = [:]
        lastUpdated = nil
        error = nil
    }

    func refresh() async {
        guard !token.isEmpty, !loading else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            let result = try await CanvasClient(token: token, host: host).load()
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                apply(result)
            }
        } catch {
            self.error = error.localizedDescription
        }
        await loadCalendar()
    }

    private func apply(_ result: CanvasSnapshot) {
        courses = result.courses
        courseOrder = Dictionary(uniqueKeysWithValues: result.courses.enumerated().map { ($1.id, $0) })
        homework = result.homework
        lessons = result.lessons
        lessonNotes = [:]
        userName = result.userName
        lastUpdated = Date()
    }

    func allowCalendar() async {
        let granted = await SchoolCalendar.requestAccess(store)
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            calendarAccess = granted ? .allowed : .denied
        }
        if granted { loadEvents() }
    }

    func loadCalendar() async {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            calendarAccess = .allowed
            loadEvents()
        case .denied, .restricted, .writeOnly:
            calendarAccess = .denied
        default:
            calendarAccess = .unknown
        }
    }

    private func loadEvents() {
        events = SchoolCalendar.events(store: store, past: 14, days: 22)
    }

    func source(for courseId: Int) -> ClassSource {
        classSources[courseId] ?? .automatic
    }

    func setSource(_ source: ClassSource, for courseId: Int) {
        if source == .automatic {
            classSources[courseId] = nil
        } else {
            classSources[courseId] = source
        }
    }

    func shownGrade(_ course: CourseGrade) -> GradeDisplay.Shown {
        GradeDisplay.shown(course: course, source: source(for: course.id), scheme: gradeScheme)
    }

    func gradePoints(for course: CourseGrade) -> Double? {
        GradeDisplay.points(for: course, source: source(for: course.id), scheme: gradeScheme)
    }

    func tint(courseId: Int?) -> Color {
        guard let courseId, let index = courseOrder[courseId] else { return DaybookColor.muted }
        return CoursePalette.color(at: index)
    }

    func course(for event: ScheduleEvent) -> CourseGrade? {
        let hit = CourseMatch.match(
            title: event.displayTitle,
            courses: courses.map { CourseMatch.Course(id: $0.id, name: $0.name, code: $0.code) }
        )
        guard let hit else { return nil }
        return courses.first { $0.id == hit.id }
    }

    func tint(for event: ScheduleEvent) -> Color {
        course(for: event).map { tint(courseId: $0.id) } ?? event.color
    }

    func events(on day: Date) -> (timed: [ScheduleEvent], allDay: [ScheduleEvent]) {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let hits = events.filter { $0.start < end && $0.displayEnd > start }
        return (hits.filter { !$0.isAllDay }, hits.filter(\.isAllDay))
    }

    func dayPlan(on day: Date) -> [DayClass] {
        let known = calendarAccess == .allowed
        let meetings = events.compactMap { event -> ClassMeeting? in
            guard !event.isAllDay, let course = course(for: event) else { return nil }
            return ClassMeeting(
                courseId: course.id,
                day: Calendar.current.startOfDay(for: event.start),
                start: event.start,
                end: event.displayEnd
            )
        }
        return LessonPlan.dayPlan(
            courses: courses.map { (id: $0.id, name: $0.name) },
            lessons: lessons,
            meetings: meetings,
            on: day,
            calendarKnown: known
        )
    }

    func lessons(on day: Date) -> [ClassLesson] {
        dayPlan(on: day).flatMap(\.lessons)
    }

    func loadLessonNotes(for dayLessons: [ClassLesson]) async {
        let missing = dayLessons.filter { $0.pageURL != nil && lessonNotes[$0.id] == nil }
        guard !missing.isEmpty, !token.isEmpty else { return }
        let client = CanvasClient(token: token, host: host)
        let notes = await withTaskGroup(of: (String, String)?.self) { group in
            for lesson in missing {
                group.addTask {
                    guard let page = lesson.pageURL,
                          let text = await client.pagePlainText(courseId: lesson.courseId, pageURL: page)
                    else { return nil }
                    return (lesson.id, text)
                }
            }
            var found: [String: String] = [:]
            for await note in group {
                if let note { found[note.0] = note.1 }
            }
            return found
        }
        for lesson in missing where notes[lesson.id] == nil {
            lessonNotes[lesson.id] = ""
        }
        for (id, text) in notes {
            lessonNotes[id] = text
        }
    }

    func homework(dueOn day: Date) -> [HomeworkItem] {
        homework.filter { item in
            guard let due = item.due else { return false }
            return Calendar.current.isDate(due, inSameDayAs: day)
        }
    }
}
