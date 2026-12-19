import SwiftUI

struct DashboardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var width: CGFloat = 0
    @State private var height: CGFloat = 800

    private var wide: Bool { width > 900 }
    private var roomy: Bool { height >= 640 }

    private var inset: CGFloat { DaybookLayout.inset(width) }
    private var contentWidth: CGFloat { max(0, min(width, 1320) - inset * 2) }
    private var bandHeight: CGFloat { roomy ? 176 : 150 }
    private var chartHeight: CGFloat { roomy ? 96 : 84 }
    private let gap: CGFloat = 14

    var body: some View {
        Group {
            if wide {
                board
            } else {
                ScrollView {
                    stack
                        .padding(.horizontal, inset)
                        .padding(.top, 16)
                        .padding(.bottom, 32)
                }
                .refreshable { await model.refresh() }
            }
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            width = size.width
            height = size.height
        }
        .task { await model.loadCalendar() }
    }

    // MARK: Layouts

    /// Wide windows: a header band over three columns, sized to the window so nothing scrolls.
    private var board: some View {
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                intro
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                hero
                    .frame(width: contentWidth * 0.4)
            }
            .frame(height: bandHeight)
            HStack(spacing: gap) {
                todayPanel
                    .frame(width: contentWidth * 0.35)
                duePanel
                    .frame(maxWidth: .infinity)
                GeometryReader { geo in
                    let room = max(0, geo.size.height - gap)
                    VStack(spacing: gap) {
                        gradesPanel
                            .frame(height: room * 0.55)
                        modulesPanel
                            .frame(height: room * 0.45)
                    }
                }
                .frame(width: contentWidth * 0.28)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.horizontal, inset)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: 1320, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Narrow windows and iPhone: the same panels, stacked, each at a set height.
    private var stack: some View {
        VStack(alignment: .leading, spacing: 16) {
            intro
            hero
                .frame(height: 172)
            duePanel
                .frame(height: 470)
            todayPanel
                .frame(height: 380)
            gradesPanel
                .frame(height: 330)
            modulesPanel
                .frame(height: 54 + CGFloat(max(1, min(model.outlines.count, 6))) * 46)
        }
    }

    // MARK: Band

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(text: Format.longDay(Date()))
                Spacer(minLength: 12)
                #if os(iOS)
                AccountMenu()
                #endif
            }
            Text(greeting)
                .font(.system(size: wide ? min(34, DaybookLayout.title(width)) : DaybookLayout.title(width), weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(summary)
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .lineLimit(wide && !roomy ? 1 : 2)
                .fixedSize(horizontal: false, vertical: !wide)
            Spacer(minLength: 10)
            statStrip
        }
    }

    private var statStrip: some View {
        HStack(spacing: 0) {
            stat(
                value: "\(dueThisWeek.count)",
                label: "Due this week",
                tint: dueThisWeek.isEmpty ? DaybookColor.moss : DaybookColor.ink
            ) { model.page = .homework }
            statDivider
            stat(
                value: "\(model.missingCount)",
                label: "Missing",
                tint: model.missingCount == 0 ? DaybookColor.moss : DaybookColor.clay
            ) { model.page = .homework }
            statDivider
            stat(value: gpa.map(Format.gpa) ?? "—", label: "GPA", tint: DaybookColor.ink) {
                model.page = .grades
            }
            statDivider
            stat(
                value: "\(timedToday.count)",
                label: timedToday.count == 1 ? "Event left" : "Events left",
                tint: DaybookColor.ink
            ) { model.page = .schedule }
        }
        .card()
    }

    private var statDivider: some View {
        Rectangle()
            .fill(DaybookColor.line)
            .frame(width: 1)
            .padding(.vertical, 12)
    }

    private func stat(value: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(label)
                    .font(.system(size: 12))
                    .foregroundStyle(DaybookColor.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.98))
    }

    private var hero: some View {
        TimelineView(.everyMinute) { context in
            let info = heroInfo(now: context.date)
            Button {
                if let url = info.url {
                    openURL(url)
                } else {
                    model.page = .schedule
                }
            } label: {
                HeroCard(info: info)
            }
            .buttonStyle(PressableStyle(scale: 0.99))
        }
    }

    private func heroInfo(now: Date) -> HeroInfo {
        let timed = todayEvents.filter { !$0.isAllDay }
        if let live = timed.first(where: { $0.start <= now && $0.end > now }) {
            let length = max(live.end.timeIntervalSince(live.start), 60)
            let after = timed.first { $0.start >= live.end }
            return HeroInfo(
                label: "Now",
                live: true,
                title: live.displayTitle,
                detail: eventDetail(live),
                progress: min(max(now.timeIntervalSince(live.start) / length, 0), 1),
                footnote: "\(Format.duration(live.end.timeIntervalSince(now))) left",
                aside: after.map { "Then \($0.displayTitle) at \(Format.time($0.start))" } ?? "Last one today",
                tint: model.tint(for: live),
                url: nil
            )
        }
        if let next = timed.first(where: { $0.start > now }) ?? model.nextEvent {
            let today = Calendar.current.isDateInToday(next.start)
            return HeroInfo(
                label: today ? "Up next" : "Next · \(Format.relativeDay(next.start))",
                live: false,
                title: next.displayTitle,
                detail: eventDetail(next),
                progress: nil,
                footnote: next.start.timeIntervalSince(now) < 48 * 3600
                    ? "Starts in \(Format.duration(next.start.timeIntervalSince(now)))"
                    : Format.longDay(next.start),
                aside: nextDeadline.map { "Next due: \($0.title)" } ?? "Nothing due soon",
                tint: model.tint(for: next),
                url: nil
            )
        }
        if let item = nextDeadline {
            return HeroInfo(
                label: "Next deadline",
                live: false,
                title: item.title,
                detail: item.course,
                progress: nil,
                footnote: Format.due(item.due),
                aside: Format.countdown(to: item.due, now: now)?.text ?? "",
                tint: model.tint(courseId: item.courseId),
                url: item.url
            )
        }
        return HeroInfo(
            label: "All clear",
            live: false,
            title: "Nothing coming up",
            detail: "No classes or deadlines on the way.",
            progress: nil,
            footnote: "Enjoy it",
            aside: "",
            tint: DaybookColor.moss,
            url: nil
        )
    }

    private func eventDetail(_ event: ScheduleEvent) -> String {
        let time = event.isAllDay ? "All day" : Format.timeRange(event.start, event.end)
        let place = [event.location, event.displayDetail].compactMap { $0 }.first { !$0.isEmpty }
        return place.map { "\(time) · \($0)" } ?? time
    }

    // MARK: Panels

    private func panel<Content: View>(
        title: String,
        detail: String?,
        action: String,
        select: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                if let detail {
                    Text(detail)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button(action: select) {
                    HStack(spacing: 3) {
                        Text(action)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.clay)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 11)
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .card()
    }

    private func panelNote(_ text: String) -> some View {
        panelNote(text) { EmptyView() }
    }

    private func panelNote<Extra: View>(_ text: String, @ViewBuilder extra: () -> Extra) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
            extra()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func moreRow(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .bold))
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(DaybookColor.muted)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Today

    private var todayPanel: some View {
        panel(title: "Today", detail: todayDetail, action: "Schedule") {
            model.page = .schedule
        } content: {
            todayBody
        }
    }

    private var todayDetail: String? {
        guard model.calendarAccess == .allowed else { return nil }
        if timedToday.isEmpty { return "Free" }
        return timedToday.count == 1 ? "1 left" : "\(timedToday.count) left"
    }

    @ViewBuilder
    private var todayBody: some View {
        switch model.calendarAccess {
        case .unknown:
            calendarPrompt("Show your classes here", detail: "Daybook reads your calendars to lay out the day hour by hour.") {
                Button("Allow calendar access") {
                    Task { await model.allowCalendar() }
                }
                .buttonStyle(PrimaryButtonStyle(expand: false))
            }
        case .denied:
            calendarPrompt("Calendar access is off", detail: "Turn it on in \(DaybookCopy.calendarPrivacy).") {
                EmptyView()
            }
        case .allowed:
            VStack(alignment: .leading, spacing: 0) {
                if !allDayToday.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(allDayToday.prefix(3)) { event in
                            Tag(text: event.displayTitle, color: model.tint(for: event))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                }
                if timedToday.isEmpty {
                    weekAhead
                } else {
                    DayRail(events: timedToday, tint: { model.tint(for: $0) })
                        .padding(.leading, 6)
                        .padding(.trailing, 12)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                        .onTapGesture { model.page = .schedule }
                }
            }
        }
    }

    private func calendarPrompt<Action: View>(_ title: String, detail: String, @ViewBuilder action: () -> Action) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(DaybookColor.slate)
                .frame(width: 64, height: 64)
                .background(DaybookColor.slate.opacity(0.12), in: Circle())
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            action()
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// With nothing left today, the column previews the week instead of sitting empty.
    private var weekAhead: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "sun.max.fill")
                    .foregroundStyle(DaybookColor.gold)
                Text("Nothing else today.")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            if !weekEvents.isEmpty {
                Eyebrow(text: "Coming up")
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                GeometryReader { geo in
                    let fitted = fit(weekEvents, height: geo.size.height, row: 42)
                    VStack(spacing: 0) {
                        ForEach(fitted.shown) { event in
                            weekRow(event)
                        }
                        if fitted.hidden > 0 {
                            moreRow("\(fitted.hidden) more this week") { model.page = .schedule }
                        }
                    }
                }
            }
        }
    }

    private func weekRow(_ event: ScheduleEvent) -> some View {
        Button {
            model.page = .schedule
        } label: {
            HStack(spacing: 12) {
                Text(event.start.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(DaybookColor.faint)
                    .frame(width: 32, alignment: .leading)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(model.tint(for: event))
                    .frame(width: 3, height: 24)
                Text(event.displayTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(event.isAllDay ? "All day" : Format.time(event.start))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(DaybookColor.muted)
            }
            .padding(.horizontal, 16)
            .frame(height: 42)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
    }

    // MARK: Due

    private var duePanel: some View {
        panel(title: "Due", detail: dueDetail, action: "Homework") {
            model.page = .homework
        } content: {
            GeometryReader { geo in
                VStack(spacing: 0) {
                    dueBody(height: geo.size.height - chartHeight - 1)
                    Rectangle()
                        .fill(DaybookColor.line)
                        .frame(height: 1)
                    Button {
                        model.page = .homework
                    } label: {
                        LoadChart(days: loadDays)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .frame(minHeight: chartHeight, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(scale: 0.99))
                }
            }
        }
    }

    private var dueDetail: String? {
        let open = dueGroups.reduce(0) { $0 + $1.items.count }
        guard open > 0 else { return nil }
        return open == 1 ? "1 open" : "\(open) open"
    }

    /// The list keeps only the rows it shows; the chart below takes whatever height is left.
    @ViewBuilder
    private func dueBody(height: CGFloat) -> some View {
        if model.loading && model.homework.isEmpty {
            SkeletonBlocks(count: 3, height: 44)
                .padding(14)
                .frame(maxHeight: max(0, height), alignment: .top)
                .clipped()
        } else if dueGroups.isEmpty {
            panelNote(model.connected ? "Nothing due in the next two weeks." : "Connect Canvas to see what’s due.")
        } else {
            VStack(spacing: 0) {
                ForEach(fitDue(height: height - 14)) { entry in
                    dueEntry(entry)
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private func dueEntry(_ entry: DueEntry) -> some View {
        switch entry {
        case .header(let title, let count, let alert):
            HStack(spacing: 6) {
                Eyebrow(text: title, color: alert ? DaybookColor.clay : DaybookColor.muted)
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(alert ? DaybookColor.clay : DaybookColor.faint)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(height: DueEntry.headerHeight, alignment: .bottom)
            .padding(.bottom, 0)
        case .item(let item, let overdue):
            dueRow(item, overdue: overdue)
        case .more(let count):
            moreRow("\(count) more in Homework") { model.page = .homework }
        }
    }

    private func dueRow(_ item: HomeworkItem, overdue: Bool) -> some View {
        TimelineView(.everyMinute) { context in
            let countdown = Format.countdown(to: item.due, now: context.date)
            Button {
                if let url = item.url { openURL(url) }
            } label: {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(overdue ? DaybookColor.clay : model.tint(courseId: item.courseId))
                        .frame(width: 3, height: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(DaybookColor.ink)
                            .lineLimit(1)
                        Text(rowCaption(item))
                            .font(.system(size: 12))
                            .foregroundStyle(DaybookColor.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    if overdue {
                        Tag(text: "Overdue", color: DaybookColor.clay)
                    } else if let countdown {
                        Text(countdown.text)
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(countdown.urgent ? DaybookColor.clay : DaybookColor.muted)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: DueEntry.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.99))
        }
    }

    private func rowCaption(_ item: HomeworkItem) -> String {
        guard let due = item.due else { return item.course }
        let when = Calendar.current.isDateInToday(due) || Calendar.current.isDateInTomorrow(due)
            ? Format.time(due)
            : Format.due(due)
        return "\(item.course) · \(when)"
    }

    /// Overdue first, then by day. Fills the list's height and folds the rest into one "more" row.
    private func fitDue(height: CGFloat) -> [DueEntry] {
        var entries: [DueEntry] = []
        var used: CGFloat = 0
        var shown = 0
        let total = dueGroups.reduce(0) { $0 + $1.items.count }
        groups: for group in dueGroups {
            if used + DueEntry.headerHeight + DueEntry.rowHeight > height { break }
            entries.append(.header(group.title, group.items.count, group.overdue))
            used += DueEntry.headerHeight
            for item in group.items {
                if used + DueEntry.rowHeight > height { break groups }
                entries.append(.item(item, group.overdue))
                used += DueEntry.rowHeight
                shown += 1
            }
        }
        guard shown < total else { return entries }
        while used + DueEntry.moreHeight > height, let last = entries.popLast() {
            used -= last.height
            if case .item = last { shown -= 1 }
        }
        if case .header? = entries.last {
            entries.removeLast()
        }
        entries.append(.more(total - shown))
        return entries
    }

    private var dueGroups: [DueGroup] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today) ?? today
        }
        let sorted = openCanvas.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let bands: [(String, Date, Date, Bool)] = [
            ("Overdue", .distantPast, today, true),
            ("Today", today, day(1), false),
            ("Tomorrow", day(1), day(2), false),
            ("This week", day(2), day(7), false),
            ("Next week", day(7), day(14), false),
        ]
        return bands.compactMap { title, from, to, overdue in
            let items = sorted.filter { item in
                guard let due = item.due else { return false }
                return due >= from && due < to
            }
            return items.isEmpty ? nil : DueGroup(title: title, items: items, overdue: overdue)
        }
    }

    private var loadDays: [LoadDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return (0..<14).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let count = openCanvas.filter { item in
                item.due.map { calendar.isDate($0, inSameDayAs: date) } ?? false
            }.count
            return LoadDay(date: date, count: count)
        }
    }

    // MARK: Grades

    private var gradesPanel: some View {
        panel(
            title: "Grades",
            detail: counted.isEmpty ? nil : (counted.count == 1 ? "1 class" : "\(counted.count) classes"),
            action: "Grades"
        ) {
            model.page = .grades
        } content: {
            gradesBody
        }
    }

    @ViewBuilder
    private var gradesBody: some View {
        if model.loading && model.courses.isEmpty {
            SkeletonBlocks(count: 3, height: 32)
                .padding(14)
        } else if model.courses.isEmpty {
            panelNote(model.connected ? "Active Canvas courses will show up here." : "Connect Canvas to see grades.")
        } else if counted.isEmpty {
            panelNote("Scores show up once Canvas posts them.")
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if wide {
                    gradeLine
                } else {
                    gradeSummary
                }
                GradeBars(courses: counted, tint: { model.tint(courseId: $0.id) }, letter: letter)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture { model.page = .grades }
        }
    }

    private var gradeSummary: some View {
        HStack(spacing: 14) {
            ZStack {
                GradeRing(value: gpa.map { $0 / 4 * 100 }, size: 64, lineWidth: 6, tint: DaybookColor.moss)
                VStack(spacing: 0) {
                    Text(gpa.map(Format.gpa) ?? "—")
                        .font(.system(size: 17, weight: .semibold, design: .serif))
                        .foregroundStyle(DaybookColor.ink)
                        .monospacedDigit()
                    Text("GPA")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                if let average {
                    summaryLine("Average", "\(Format.number(average))%")
                }
                if let best = counted.max(by: { ($0.score ?? 0) < ($1.score ?? 0) }) {
                    summaryLine("Strongest", "\(best.name) · \(letter(best))")
                }
                if counted.count > 1, let low = counted.min(by: { ($0.score ?? 0) < ($1.score ?? 0) }) {
                    summaryLine("Watch", "\(low.name) · \(letter(low))")
                }
            }
        }
    }

    /// Wide windows already show GPA in the stat strip, so the panel keeps to one line.
    private var gradeLine: some View {
        HStack(spacing: 14) {
            if let average {
                compactFact("Average", "\(Format.number(average))%")
            }
            if counted.count > 1, let low = counted.min(by: { ($0.score ?? 0) < ($1.score ?? 0) }) {
                compactFact("Watch", low.name)
            }
            Spacer(minLength: 0)
        }
    }

    private func compactFact(_ label: String, _ value: String) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(DaybookColor.faint)
            Text(value)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(DaybookColor.ink)
                .lineLimit(1)
        }
    }

    private func summaryLine(_ label: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(DaybookColor.faint)
                .frame(width: 64, alignment: .leading)
            Text(value)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(DaybookColor.ink)
                .lineLimit(1)
        }
    }

    private func letter(_ course: CourseGrade) -> String {
        (course.letter(using: model.gradeScheme) ?? "—").replacingOccurrences(of: "-", with: "−")
    }

    // MARK: Modules

    private var modulesPanel: some View {
        panel(title: "Modules", detail: nil, action: "Modules") {
            model.page = .lessons
        } content: {
            modulesBody
        }
    }

    @ViewBuilder
    private var modulesBody: some View {
        if model.loading && model.outlines.isEmpty {
            SkeletonBlocks(count: 3, height: 36)
                .padding(14)
        } else if model.outlines.isEmpty {
            panelNote(model.connected ? "Course modules will show up here." : "Connect Canvas to see modules.")
        } else {
            GeometryReader { geo in
                let fitted = fit(model.outlines, height: geo.size.height - 8, row: 46)
                VStack(spacing: 0) {
                    ForEach(fitted.shown) { outline in
                        moduleRow(outline)
                    }
                    if fitted.hidden > 0 {
                        moreRow("\(fitted.hidden) more classes") { model.page = .lessons }
                    }
                }
                .padding(.top, 4)
            }
        }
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
                VStack(alignment: .leading, spacing: 1) {
                    Text(outline.course)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                    Text(current?.name ?? (outline.modules.isEmpty ? "No modules" : "\(outline.modules.count) modules"))
                        .font(.system(size: 12))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(DaybookColor.faint)
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
    }

    // MARK: Data

    private func fit<Item>(_ items: [Item], height: CGFloat, row: CGFloat, more: CGFloat = 32) -> (shown: [Item], hidden: Int) {
        let all = max(0, Int(height / row))
        if items.count <= all { return (items, 0) }
        let room = max(0, Int((height - more) / row))
        return (Array(items.prefix(room)), items.count - room)
    }

    private var greeting: String {
        if let name = model.firstName {
            return "\(Format.greeting()), \(name)"
        }
        return Format.greeting()
    }

    private var summary: String {
        let next: String
        let now = Date()
        if let live = timedToday.first(where: { $0.start <= now }) {
            next = "\(live.displayTitle) is happening now."
        } else if let upcoming = timedToday.first {
            next = "\(upcoming.displayTitle) is next at \(Format.time(upcoming.start))."
        } else {
            next = "Nothing else on the calendar today."
        }
        let due = dueThisWeek.count
        if due == 0 { return next }
        let work = due == 1 ? "1 thing is due this week." : "\(due) things are due this week."
        return "\(next) \(work)"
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
    }

    private var timedToday: [ScheduleEvent] {
        todayEvents.filter { !$0.isAllDay }
    }

    private var allDayToday: [ScheduleEvent] {
        todayEvents.filter(\.isAllDay)
    }

    private var weekEvents: [ScheduleEvent] {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
        let horizon = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        return model.events
            .filter { $0.start >= start && $0.start < horizon }
            .sorted { $0.start < $1.start }
    }

    private var openCanvas: [HomeworkItem] {
        model.homework.filter { !$0.done && $0.due != nil }
    }

    private var nextDeadline: HomeworkItem? {
        let now = Date()
        return openCanvas
            .filter { ($0.due ?? .distantPast) > now }
            .min { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    private var dueThisWeek: [HomeworkItem] {
        let start = Calendar.current.startOfDay(for: Date())
        let horizon = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
        return openCanvas.filter { item in
            guard let due = item.due else { return false }
            return due >= start && due < horizon
        }
    }

    private var counted: [CourseGrade] {
        model.courses.filter { $0.score != nil }
    }

    private var average: Double? {
        let scores = counted.compactMap(\.score)
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / Double(scores.count)
    }

    private var gpa: Double? {
        let points = counted.compactMap { model.gradePoints(for: $0) }
        guard !points.isEmpty else { return nil }
        return points.reduce(0, +) / Double(points.count)
    }
}

// MARK: - Pieces

private struct HeroInfo {
    var label: String
    var live: Bool
    var title: String
    var detail: String
    var progress: Double?
    var footnote: String
    var aside: String
    var tint: Color
    var url: URL?
}

private struct HeroCard: View {
    let info: HeroInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if info.live {
                    PulseDot(color: DaybookColor.clay, size: 7)
                }
                Eyebrow(text: info.label, color: info.live ? DaybookColor.clay : DaybookColor.paper.opacity(0.6))
                Spacer(minLength: 0)
            }
            Text(info.title)
                .font(.system(size: 26, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.paper)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(info.detail)
                .font(.system(size: 13.5))
                .foregroundStyle(DaybookColor.paper.opacity(0.65))
                .lineLimit(1)
            Spacer(minLength: 6)
            if let progress = info.progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(DaybookColor.paper.opacity(0.15))
                        Capsule()
                            .fill(DaybookColor.clay)
                            .frame(width: max(6, geo.size.width * progress))
                    }
                }
                .frame(height: 6)
            }
            HStack(spacing: 10) {
                Text(info.footnote)
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(DaybookColor.paper)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(info.aside)
                    .font(.system(size: 12.5))
                    .foregroundStyle(DaybookColor.paper.opacity(0.6))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [info.tint.opacity(0.45), .clear],
                startPoint: .topTrailing,
                endPoint: .center
            )
        )
        .background(DaybookColor.ink)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}

/// Today from now to the last event, scaled to whatever height the column has.
private struct DayRail: View {
    let events: [ScheduleEvent]
    let tint: (ScheduleEvent) -> Color

    private let gutter: CGFloat = 52

    var body: some View {
        TimelineView(.everyMinute) { context in
            GeometryReader { geo in
                let now = context.date
                let dayStart = Calendar.current.startOfDay(for: now)
                let range = hours(now: now, dayStart: dayStart)
                let hourHeight = geo.size.height / CGFloat(range.end - range.start)
                ZStack(alignment: .topLeading) {
                    grid(range: range, hourHeight: hourHeight)
                    blocks(range: range, hourHeight: hourHeight, dayStart: dayStart, width: geo.size.width)
                    nowLine(now: now, range: range, hourHeight: hourHeight, dayStart: dayStart, height: geo.size.height)
                }
            }
        }
    }

    private func hours(now: Date, dayStart: Date) -> (start: Int, end: Int) {
        let dayEnd = dayStart.addingTimeInterval(24 * 3600)
        let first = min(now, events.first?.start ?? now)
        let last = events.map(\.displayEnd).max() ?? now
        var start = Int((max(first, dayStart).timeIntervalSince(dayStart) / 3600).rounded(.down))
        let end = min(24, max(Int((min(last, dayEnd).timeIntervalSince(dayStart) / 3600).rounded(.up)), start + 4))
        if end - start < 4 { start = max(0, end - 4) }
        return (start, end)
    }

    private func y(_ date: Date, start: Int, hourHeight: CGFloat, dayStart: Date) -> CGFloat {
        CGFloat(date.timeIntervalSince(dayStart) / 3600 - Double(start)) * hourHeight
    }

    private func grid(range: (start: Int, end: Int), hourHeight: CGFloat) -> some View {
        let step = hourHeight < 28 ? 2 : 1
        return ForEach(range.start...range.end, id: \.self) { hour in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(DaybookColor.line.opacity((hour - range.start) % step == 0 ? 1 : 0.45))
                    .frame(height: 1)
                    .padding(.leading, gutter)
                if (hour - range.start) % step == 0 {
                    Text(Format.hourLabel(hour))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.faint)
                        .frame(width: gutter - 10, alignment: .trailing)
                }
            }
            .frame(height: 14)
            .offset(y: CGFloat(hour - range.start) * hourHeight - 7)
        }
    }

    private func blocks(range: (start: Int, end: Int), hourHeight: CGFloat, dayStart: Date, width: CGFloat) -> some View {
        let dayEnd = dayStart.addingTimeInterval(24 * 3600)
        let area = width - gutter - 8
        return ForEach(TimelineLayout.place(events)) { item in
            let event = item.event
            let top = max(0, y(max(event.start, dayStart), start: range.start, hourHeight: hourHeight, dayStart: dayStart))
            let bottom = y(min(event.displayEnd, dayEnd), start: range.start, hourHeight: hourHeight, dayStart: dayStart)
            let blockHeight = max(bottom - top, 22)
            let columnWidth = area / CGFloat(item.columns)
            EventBlock(event: event, tint: tint(event), height: blockHeight - 2)
                .frame(width: max(columnWidth - 4, 20), height: blockHeight - 2)
                .offset(x: gutter + 8 + columnWidth * CGFloat(item.column), y: top + 1)
        }
    }

    @ViewBuilder
    private func nowLine(now: Date, range: (start: Int, end: Int), hourHeight: CGFloat, dayStart: Date, height: CGFloat) -> some View {
        let position = y(now, start: range.start, hourHeight: hourHeight, dayStart: dayStart)
        if position >= 0 && position <= height {
            NowIndicator(date: now, gutter: gutter)
                .offset(y: position - 10)
                .allowsHitTesting(false)
        }
    }
}

private struct DueGroup {
    let title: String
    let items: [HomeworkItem]
    let overdue: Bool
}

private enum DueEntry: Identifiable {
    case header(String, Int, Bool)
    case item(HomeworkItem, Bool)
    case more(Int)

    static let headerHeight: CGFloat = 28
    static let rowHeight: CGFloat = 44
    static let moreHeight: CGFloat = 32

    var id: String {
        switch self {
        case .header(let title, _, _): "header-\(title)"
        case .item(let item, _): "item-\(item.id)"
        case .more: "more"
        }
    }

    var height: CGFloat {
        switch self {
        case .header: Self.headerHeight
        case .item: Self.rowHeight
        case .more: Self.moreHeight
        }
    }
}

private struct LoadDay: Identifiable {
    let date: Date
    let count: Int
    var id: Date { date }
}

/// Assignments due per day for the next two weeks, so heavy days stand out.
private struct LoadChart: View {
    let days: [LoadDay]

    private var peak: Int { max(days.map(\.count).max() ?? 0, 3) }
    private var total: Int { days.reduce(0) { $0 + $1.count } }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Eyebrow(text: "Next 14 days")
                Spacer()
                Text(total == 1 ? "1 due" : "\(total) due")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
            }
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    column(day, today: index == 0)
                }
            }
        }
    }

    private func column(_ day: LoadDay, today: Bool) -> some View {
        let weekend = Calendar.current.isDateInWeekend(day.date)
        let color = today ? DaybookColor.clay : DaybookColor.ink.opacity(weekend ? 0.25 : 0.55)
        return VStack(spacing: 4) {
            GeometryReader { geo in
                let room = max(0, geo.size.height - 14)
                VStack(spacing: 2) {
                    Spacer(minLength: 0)
                    if day.count > 0 {
                        Text("\(day.count)")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(today ? DaybookColor.clay : DaybookColor.muted)
                    }
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(day.count == 0 ? DaybookColor.line : color)
                        .frame(height: day.count == 0 ? 3 : max(4, room * CGFloat(day.count) / CGFloat(peak)))
                }
                .frame(maxWidth: .infinity)
            }
            Text(day.date.formatted(.dateTime.weekday(.narrow)))
                .font(.system(size: 10, weight: today ? .bold : .medium))
                .foregroundStyle(today ? DaybookColor.clay : DaybookColor.faint)
        }
        .frame(maxWidth: .infinity)
        .help("\(Format.relativeDay(day.date)): \(day.count == 1 ? "1 assignment" : "\(day.count) assignments")")
    }
}

/// One bar per class, stretched to fill the grades panel.
private struct GradeBars: View {
    let courses: [CourseGrade]
    let tint: (CourseGrade) -> Color
    let letter: (CourseGrade) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(courses) { course in
                HStack(spacing: 8) {
                    Text(course.name)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                        .frame(width: 104, alignment: .leading)
                    GeometryReader { geo in
                        let score = min(max(course.score ?? 0, 0), 100)
                        let width = geo.size.width * score / 100
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(tint(course).opacity(0.16))
                            Capsule()
                                .fill(tint(course))
                                .frame(width: max(score > 0 ? 4 : 0, width))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 7)
                    Text(letter(course))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(tint(course))
                        .frame(width: 30, alignment: .trailing)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
