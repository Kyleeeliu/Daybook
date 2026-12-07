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
    var events: [ScheduleEvent] = []
    var loading = false
    var error: String?
    var lastUpdated: Date?
    var calendarAccess: CalendarAccess = .unknown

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
        events = SchoolCalendar.events(store: store)
    }

    func tint(courseId: Int?) -> Color {
        guard let courseId, let index = courseOrder[courseId] else { return DaybookColor.muted }
        return CoursePalette.color(at: index)
    }

    func course(for event: ScheduleEvent) -> CourseGrade? {
        let title = event.displayTitle.lowercased()
        guard title.count >= 4 else { return nil }
        return courses.first { course in
            let name = course.name.lowercased()
            return title.contains(name) || name.contains(title)
        }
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

    func homework(dueOn day: Date) -> [HomeworkItem] {
        homework.filter { item in
            guard let due = item.due else { return false }
            return Calendar.current.isDate(due, inSameDayAs: day)
        }
    }
}
