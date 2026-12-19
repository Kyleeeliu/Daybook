import Foundation

enum Format {
    static func greeting(_ date: Date = Date()) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    static func longDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    static func shortDay(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    static func relativeDay(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: Date()),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
        if days > 0 && days < 7 { return date.formatted(.dateTime.weekday(.wide)) }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func timeRange(_ start: Date, _ end: Date) -> String {
        guard end > start else { return time(start) }
        return (start..<end).formatted(.interval.hour().minute())
    }

    static func due(_ date: Date?) -> String {
        guard let date else { return "No due date" }
        return "\(relativeDay(date)), \(time(date))"
    }

    /// Full date and time, for an assignment's own page.
    static func dueDetail(_ date: Date?) -> String {
        guard let date else { return "No due date" }
        return "\(longDay(date)) at \(time(date))"
    }

    static func ago(_ date: Date, now: Date) -> String {
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 1 { return "just now" }
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 48 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }

    static func countdown(to date: Date?, now: Date) -> (text: String, urgent: Bool)? {
        guard let date else { return nil }
        let seconds = date.timeIntervalSince(now)
        guard seconds > 0, seconds < 48 * 3600 else { return nil }
        let minutes = Int(seconds / 60)
        if minutes < 60 { return ("in \(max(minutes, 1))m", true) }
        let hours = minutes / 60
        if hours < 24 {
            let rest = minutes % 60
            let text = hours >= 6 || rest == 0 ? "in \(hours)h" : "in \(hours)h \(rest)m"
            return (text, hours < 6)
        }
        return ("in \(hours / 24)d \(hours % 24)h", false)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    static func number(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    static func points(_ value: Double?) -> String? {
        guard let value else { return nil }
        return "\(number(value)) pts"
    }

    static func hourLabel(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour % 24, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(.dateTime.hour())
    }

    static func gpa(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    static func initials(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return "W" }
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return String(letters).uppercased()
    }
}
