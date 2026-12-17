import SwiftUI

struct DashboardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var width: CGFloat = 0

    private var wide: Bool { width > 900 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: wide ? 28 : 22) {
                header
                glance
                if wide {
                    HStack(alignment: .top, spacing: 16) {
                        VStack(alignment: .leading, spacing: 16) {
                            todaySection
                            dueSection
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 16) {
                            gradesSection
                            lessonsSection
                        }
                        .frame(width: min(360, width * 0.36), alignment: .leading)
                    }
                } else {
                    todaySection
                    dueSection
                    gradesSection
                    lessonsSection
                }
            }
            .padding(.horizontal, DaybookLayout.inset(width))
            .padding(.top, wide ? 24 : 16)
            .padding(.bottom, 48)
            .frame(maxWidth: 1120, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .refreshable { await model.refresh() }
        .task { await model.loadCalendar() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: Format.longDay(Date()))
            HStack(alignment: .firstTextBaseline) {
                Text(greeting)
                    .font(.system(size: DaybookLayout.title(width), weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 12)
                #if os(iOS)
                AccountMenu()
                #endif
            }
            Text(summary)
                .font(.system(size: 16))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 640, alignment: .leading)
    }

    private var greeting: String {
        if let name = model.firstName {
            return "\(Format.greeting()), \(name)"
        }
        return Format.greeting()
    }

    private var summary: String {
        let next: String
        if let live = liveEvent {
            next = "\(live.displayTitle) is happening now."
        } else if let nextUp {
            next = "\(nextUp.displayTitle) is next at \(Format.time(nextUp.start))."
        } else {
            next = "Nothing else on the calendar today."
        }
        let due = dueThisWeek.count
        if due == 0 { return next }
        let work = due == 1 ? "1 thing is due this week." : "\(due) things are due this week."
        return "\(next) \(work)"
    }

    private var glance: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: width > 720 ? 180 : 148), spacing: 12)], spacing: 12) {
            glanceTile(
                label: liveEvent == nil ? "Next" : "Now",
                value: nextValue,
                caption: nextCaption,
                tint: liveEvent == nil ? DaybookColor.slate : DaybookColor.clay
            ) { model.page = .schedule }
            glanceTile(
                label: "Due",
                value: dueThisWeek.isEmpty ? "None" : "\(dueThisWeek.count)",
                caption: dueThisWeek.isEmpty ? "Nothing this week" : (dueThisWeek.count == 1 ? "This week" : "This week"),
                tint: DaybookColor.clay
            ) { model.page = .homework }
            glanceTile(
                label: "Missing",
                value: "\(model.missingCount)",
                caption: model.missingCount == 0 ? "All caught up" : (model.missingCount == 1 ? "Needs a look" : "Need a look"),
                tint: model.missingCount == 0 ? DaybookColor.moss : DaybookColor.clay
            ) { model.page = .homework }
            glanceTile(
                label: "GPA",
                value: gpa.map(Format.gpa) ?? "—",
                caption: counted.isEmpty ? "No scores yet" : (counted.count == 1 ? "1 class" : "\(counted.count) classes"),
                tint: DaybookColor.moss
            ) { model.page = .grades }
        }
    }

    private func glanceTile(
        label: String,
        value: String,
        caption: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: label, color: tint)
                Text(value)
                    .font(.system(size: 26, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(caption)
                    .font(.system(size: 13))
                    .foregroundStyle(DaybookColor.muted)
                    .lineLimit(1)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            .card()
        }
        .buttonStyle(PressableStyle())
    }

    private var todaySection: some View {
        section(title: "Today", action: "Schedule") {
            model.page = .schedule
        } content: {
            todayBody
        }
    }

    private var dueSection: some View {
        section(title: "Due next", action: "Homework") {
            model.page = .homework
        } content: {
            dueBody
        }
    }

    private var gradesSection: some View {
        section(title: "Grades", action: "Grades") {
            model.page = .grades
        } content: {
            gradesBody
        }
    }

    private var lessonsSection: some View {
        section(title: "Modules", action: "Modules") {
            model.page = .lessons
        } content: {
            modulesBody
        }
    }

    private func section<Content: View>(
        title: String,
        action: String,
        beta: Bool = false,
        select: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                if beta {
                    Tag(text: "Beta", color: DaybookColor.gold)
                }
                Spacer(minLength: 8)
                Button(action, action: select)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DaybookColor.clay)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var todayBody: some View {
        switch model.calendarAccess {
        case .unknown:
            note("Calendar access hasn’t been decided yet.") {
                Button("Allow calendar access") {
                    Task { await model.allowCalendar() }
                }
                .buttonStyle(PrimaryButtonStyle(expand: false))
            }
        case .denied:
            note("Calendar access is off. Turn it on in \(DaybookCopy.calendarPrivacy).")
        case .allowed:
            if todayEvents.isEmpty {
                note(laterCount == 0 ? "Nothing else on the calendar in the next week." : "Nothing else today. \(laterCount == 1 ? "1 event" : "\(laterCount) events") later this week.")
            } else {
                stacked(todayEvents) { event in
                    eventRow(event)
                }
                if laterCount > 0 {
                    Text(laterCount == 1 ? "1 more later this week" : "\(laterCount) more later this week")
                        .font(.system(size: 13))
                        .foregroundStyle(DaybookColor.muted)
                        .padding(.top, 2)
                }
            }
        }
    }

    @ViewBuilder
    private var dueBody: some View {
        if model.loading && model.homework.isEmpty {
            SkeletonBlocks(count: 3, height: 52)
        } else if shownOverdue.isEmpty && shownDue.isEmpty {
            note(model.connected ? "Nothing due in the next two weeks." : "Connect Canvas to see what’s due.")
        } else {
            stacked(shownOverdue + shownDue) { item in
                canvasRow(item, overdue: shownOverdue.contains(item))
            }
        }
    }

    @ViewBuilder
    private var gradesBody: some View {
        if model.loading && model.courses.isEmpty {
            SkeletonBlocks(count: 3, height: 48)
        } else if model.courses.isEmpty {
            note(model.connected ? "Active Canvas courses will show up here." : "Connect Canvas to see grades.")
        } else if counted.isEmpty {
            note("Scores show up once Canvas posts them.")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(gpa.map(Format.gpa) ?? "—")
                        .font(.system(size: 32, weight: .semibold, design: .serif))
                        .foregroundStyle(DaybookColor.ink)
                    Text("GPA")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.muted)
                    Spacer()
                    Text(counted.count == 1 ? "1 class" : "\(counted.count) classes")
                        .font(.system(size: 13))
                        .foregroundStyle(DaybookColor.muted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                Rectangle().fill(DaybookColor.line).frame(height: 1)
                stackedRows(Array(counted.prefix(4))) { course in
                    gradeRow(course)
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private var modulesBody: some View {
        if model.loading && model.outlines.isEmpty {
            SkeletonBlocks(count: 3, height: 52)
        } else if model.outlines.isEmpty {
            note(model.connected ? "Course modules will show up here." : "Connect Canvas to see modules.")
        } else {
            stacked(model.outlines) { outline in
                moduleRow(outline)
            }
        }
    }

    private func eventRow(_ event: ScheduleEvent) -> some View {
        let now = Date()
        let live = !event.isAllDay && event.start <= now && event.end > now
        return Button {
            model.page = .schedule
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(live ? DaybookColor.clay : model.tint(for: event))
                    .frame(width: 3, height: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.displayTitle)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                    Text(event.isAllDay ? "All day" : Format.timeRange(event.start, event.end))
                        .font(.system(size: 12.5))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(live ? "Now" : (event.isAllDay ? "All day" : Format.time(event.start)))
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(live ? DaybookColor.clay : DaybookColor.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
    }

    private func canvasRow(_ item: HomeworkItem, overdue: Bool) -> some View {
        TimelineView(.everyMinute) { context in
            let countdown = Format.countdown(to: item.due, now: context.date)
            Button {
                if let url = item.url { openURL(url) }
            } label: {
                HStack(spacing: 12) {
                    Circle()
                        .fill(overdue ? DaybookColor.clay : model.tint(courseId: item.courseId))
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(DaybookColor.ink)
                            .lineLimit(1)
                        Text(item.course)
                            .font(.system(size: 12.5))
                            .foregroundStyle(DaybookColor.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 2) {
                        if let due = item.due {
                            Text(overdue ? "Overdue" : Format.relativeDay(due))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(overdue ? DaybookColor.clay : DaybookColor.muted)
                        }
                        if let countdown, !overdue {
                            Text(countdown.text)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(countdown.urgent ? DaybookColor.clay : DaybookColor.faint)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.99))
        }
    }

    private func gradeRow(_ course: CourseGrade) -> some View {
        let letter = (course.letter(using: model.gradeScheme) ?? "—").replacingOccurrences(of: "-", with: "−")
        let tint = model.tint(courseId: course.id)
        return Button {
            model.page = .grades
        } label: {
            HStack(spacing: 12) {
                Text(letter)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 28)
                    .background(tint.opacity(0.13), in: Capsule())
                Text(course.name)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let score = course.score {
                    Text("\(Format.number(score))%")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
    }

    private func moduleRow(_ outline: CourseOutline) -> some View {
        let current = ModuleFocus.module(in: outline.modules)
        return Button {
            model.moduleCourseId = outline.courseId
            model.page = .lessons
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(model.tint(courseId: outline.courseId))
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(outline.course)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                    Text(current?.name ?? (outline.modules.isEmpty ? "No modules" : "\(outline.modules.count) modules"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
    }

    private func stacked<Item: Identifiable, Row: View>(
        _ items: [Item],
        @ViewBuilder row: @escaping (Item) -> Row
    ) -> some View where Item.ID: Hashable {
        VStack(spacing: 0) {
            stackedRows(items, row: row)
        }
        .card()
    }

    private func stackedRows<Item: Identifiable, Row: View>(
        _ items: [Item],
        @ViewBuilder row: @escaping (Item) -> Row
    ) -> some View where Item.ID: Hashable {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            row(item)
            if index < items.count - 1 {
                Rectangle()
                    .fill(DaybookColor.line)
                    .frame(height: 1)
                    .padding(.leading, 16)
            }
        }
    }

    private func note(_ text: String) -> some View {
        note(text) { EmptyView() }
    }

    private func note<Extra: View>(_ text: String, @ViewBuilder extra: () -> Extra) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text)
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
            extra()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var nextValue: String {
        if let live = liveEvent { return live.displayTitle }
        if let nextUp { return Format.time(nextUp.start) }
        return "Clear"
    }

    private var nextCaption: String {
        if liveEvent != nil { return "Happening now" }
        if let nextUp { return nextUp.displayTitle }
        return "Nothing coming up"
    }

    private var liveEvent: ScheduleEvent? {
        let now = Date()
        return todayEvents.first { !$0.isAllDay && $0.start <= now && $0.end > now }
    }

    private var nextUp: ScheduleEvent? {
        let now = Date()
        return todayEvents.first { !$0.isAllDay && $0.start > now } ?? model.nextEvent
    }

    private var todayEvents: [ScheduleEvent] {
        let calendar = Calendar.current
        let now = Date()
        let start = calendar.startOfDay(for: now)
        return model.events
            .filter { event in
                guard calendar.isDate(event.start, inSameDayAs: start) || (event.isAllDay && event.start <= start && event.end > start) else {
                    return false
                }
                if event.isAllDay { return event.end > start }
                return event.end > now
            }
            .sorted { $0.start < $1.start }
            .prefix(6)
            .map { $0 }
    }

    private var laterCount: Int {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
        let horizon = calendar.date(byAdding: .day, value: 7, to: calendar.startOfDay(for: Date())) ?? start
        return model.events.filter { $0.start >= start && $0.start < horizon }.count
    }

    private var openCanvas: [HomeworkItem] {
        model.homework.filter { !$0.done && $0.due != nil }
    }

    private var overdueCanvas: [HomeworkItem] {
        let start = Calendar.current.startOfDay(for: Date())
        return openCanvas
            .filter { item in
                guard let due = item.due else { return false }
                return due < start
            }
            .sorted { ($0.due ?? .distantPast) < ($1.due ?? .distantPast) }
    }

    private var shownOverdue: [HomeworkItem] {
        Array(overdueCanvas.prefix(2))
    }

    private var dueThisWeek: [HomeworkItem] {
        let start = Calendar.current.startOfDay(for: Date())
        let horizon = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
        return openCanvas
            .filter { item in
                guard let due = item.due else { return false }
                return due >= start && due < horizon
            }
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    private var shownDue: [HomeworkItem] {
        let start = Calendar.current.startOfDay(for: Date())
        let horizon = Calendar.current.date(byAdding: .day, value: 14, to: start) ?? start
        let overdueIDs = Set(shownOverdue.map(\.id))
        return openCanvas
            .filter { item in
                guard let due = item.due, !overdueIDs.contains(item.id) else { return false }
                return due >= start && due < horizon
            }
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            .prefix(4)
            .map { $0 }
    }

    private var counted: [CourseGrade] {
        model.courses.filter { $0.score != nil }
    }

    private var gpa: Double? {
        let points = counted.compactMap { model.gradePoints(for: $0) }
        guard !points.isEmpty else { return nil }
        return points.reduce(0, +) / Double(points.count)
    }
}
