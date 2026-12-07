import EventKit
import SwiftUI

struct ScheduleEvent: Identifiable, Hashable {
    let id: String
    let title: String
    let displayTitle: String
    let displayDetail: String?
    let start: Date
    let end: Date
    let isAllDay: Bool
    let calendar: String
    let color: Color
    let location: String?

    var displayEnd: Date { end > start ? end : start.addingTimeInterval(15 * 60) }
}

enum CalendarAccess {
    case unknown
    case allowed
    case denied
}

enum SchoolCalendar {
    static func requestAccess(_ store: EKEventStore) async -> Bool {
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    /// Every calendar the device has. `past` includes days before today so Lessons can look backward.
    static func events(store: EKEventStore, past: Int = 0, days: Int = 14) -> [ScheduleEvent] {
        let today = Calendar.current.startOfDay(for: Date())
        let start = Calendar.current.date(byAdding: .day, value: -past, to: today) ?? today
        let end = Calendar.current.date(byAdding: .day, value: days, to: today) ?? today
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let mapped = store.events(matching: predicate)
            .sorted {
                if $0.startDate != $1.startDate { return $0.startDate < $1.startDate }
                return calendarRank($0.calendar.title) < calendarRank($1.calendar.title)
            }
            .map(makeEvent)
        var seen = Set<String>()
        let events = mapped.filter { event in
            let key = "\(event.title)|\(event.isAllDay)|\(event.start.timeIntervalSince1970)|\(event.end.timeIntervalSince1970)"
            return seen.insert(key).inserted
        }
        return events
    }

    private static func makeEvent(_ event: EKEvent) -> ScheduleEvent {
        let title = event.title ?? "Busy"
        let parts = split(title)
        return ScheduleEvent(
            id: "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSince1970)",
            title: title,
            displayTitle: parts.title,
            displayDetail: parts.detail,
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            calendar: event.calendar.title,
            color: event.calendar.cgColor.map { Color(cgColor: $0) } ?? DaybookColor.muted,
            location: event.location
        )
    }

    private static func calendarRank(_ title: String) -> Int {
        title.lowercased().contains("untitled") ? 1 : 0
    }

    private static func split(_ raw: String) -> (title: String, detail: String?) {
        var text = raw.trimmingCharacters(in: .whitespaces)
        if text.hasSuffix(")"), let open = text.range(of: " (", options: .backwards) {
            let inner = String(text[open.upperBound..<text.index(before: text.endIndex)])
            let prefix = String(text[..<open.lowerBound])
            let prefixWords = Set(words(prefix))
            let innerWords = words(inner)
            if !innerWords.isEmpty, innerWords.allSatisfy(prefixWords.contains) {
                text = prefix
            }
        }
        if let dash = text.range(of: " - ") {
            let head = text[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
            let tail = text[dash.upperBound...].trimmingCharacters(in: .whitespaces)
            if !head.isEmpty, !tail.isEmpty { return (head, tail) }
        }
        return (text, nil)
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}
