import SwiftUI

private struct HomeworkSection: Identifiable {
    let id: String
    let title: String
    let detail: String
    let date: Date?
    let overdue: Bool
    let attention: Bool
    let items: [HomeworkItem]
}

struct HomeworkView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: HomeworkList.Filter = .all
    @State private var courseFilter: Int?
    @State private var query = ""
    @State private var detail: HomeworkItem?
    @State private var width: CGFloat = 0

    private var wide: Bool { width > 760 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header
                controls
                if let error = model.error {
                    Banner(text: error)
                        .transition(.opacity)
                }
                content
            }
            .padding(.horizontal, DaybookLayout.inset(width))
            .padding(.top, wide ? 28 : 16)
            .padding(.bottom, 48)
            .frame(maxWidth: 1060, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .refreshable { await model.refresh() }
        .sheet(item: $detail) { item in
            HomeworkDetail(itemID: item.id)
        }
    }

    private var syncColor: Color {
        if model.error != nil { return DaybookColor.clay }
        if let updated = model.lastUpdated, Date().timeIntervalSince(updated) >= 2 * 60 * 60, !model.loading {
            return DaybookColor.gold
        }
        return DaybookColor.faint
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Format.longDay(Date()))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DaybookColor.muted)
            Text(greetingLine)
                .font(.system(size: DaybookLayout.title(width), weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(summary)
                .font(.system(size: 16))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
            TimelineView(.everyMinute) { context in
                Text(model.syncDescription(now: context.date))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(syncColor)
                    .contentTransition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            #if os(iOS)
            AccountMenu()
            #endif
        }
    }

    private var greetingLine: String {
        if let name = model.firstName {
            return "\(Format.greeting()), \(name)."
        }
        return "\(Format.greeting())."
    }

    private var summary: String {
        let calendar = Calendar.current
        let open = model.homework.filter { !$0.done }
        let today = open.filter { item in item.due.map(calendar.isDateInToday) ?? false }.count
        let tomorrow = open.filter { item in item.due.map(calendar.isDateInTomorrow) ?? false }.count
        var parts: [String] = []
        if today == 1 {
            parts.append("One thing due today")
        } else if today > 1 {
            parts.append("\(today) due today")
        }
        if tomorrow == 1 {
            parts.append("One due tomorrow")
        } else if tomorrow > 1 {
            parts.append("\(tomorrow) due tomorrow")
        }
        if model.missingCount == 1 {
            parts.append("One missing")
        } else if model.missingCount > 1 {
            parts.append("\(model.missingCount) missing")
        }
        if parts.isEmpty {
            if model.loading && model.lastUpdated == nil { return "Checking Canvas…" }
            if open.isEmpty { return "You’re all caught up." }
            return open.count == 1 ? "One assignment coming up." : "\(open.count) assignments coming up."
        }
        return parts.joined(separator: " · ")
    }

    private func setFilter(_ value: HomeworkList.Filter) {
        withAnimation(Motion.settle) { filter = value }
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                searchField
                    .frame(maxWidth: 280)
                filterPicker
                Spacer(minLength: 8)
                courseMenu
            }
            VStack(alignment: .leading, spacing: 10) {
                searchField
                filterPicker
                courseMenu
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DaybookColor.muted)
            TextField("Search titles or classes", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .autocorrectionDisabled()
                .accessibilityLabel("Search titles or classes")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(DaybookColor.faint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DaybookColor.card, in: Capsule())
        .overlay(Capsule().strokeBorder(DaybookColor.line))
    }

    private var filterPicker: some View {
        PillPicker(
            options: HomeworkList.Filter.allCases.map { PillOption(value: $0, label: $0.title) },
            selection: $filter,
            compact: true
        )
    }

    private var courseMenu: some View {
        Menu {
            Button {
                withAnimation(Motion.spring) { courseFilter = nil }
            } label: {
                if courseFilter == nil { Image(systemName: "checkmark") }
                Text("All classes")
            }
            Divider()
            ForEach(model.courses) { course in
                Button {
                    withAnimation(Motion.spring) { courseFilter = course.id }
                } label: {
                    if courseFilter == course.id { Image(systemName: "checkmark") }
                    Text(course.name)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(courseFilter.map { model.tint(courseId: $0) } ?? DaybookColor.faint)
                    .frame(width: 8, height: 8)
                Text(courseFilter.flatMap { id in model.courses.first { $0.id == id }?.name } ?? "All classes")
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(DaybookColor.muted)
            }
            .foregroundStyle(DaybookColor.ink)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(DaybookColor.card, in: Capsule())
            .overlay(Capsule().strokeBorder(DaybookColor.line))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var filtered: [HomeworkItem] {
        model.homework.filter {
            HomeworkList.includes($0, filter: filter, courseId: courseFilter, query: query, now: Date())
        }
    }

    /// The nearest open deadline in the current list. It is shown once, above the days.
    private var upNext: HomeworkItem? {
        filtered
            .filter { !$0.done && $0.due != nil }
            .min { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    private func grouped(_ items: [HomeworkItem], now: Date = Date()) -> [HomeworkSection] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var overdue: [HomeworkItem] = []
        var undated: [HomeworkItem] = []
        var byDay: [Date: [HomeworkItem]] = [:]
        for item in items {
            guard let due = item.due else {
                undated.append(item)
                continue
            }
            if due < today {
                overdue.append(item)
            } else {
                byDay[calendar.startOfDay(for: due), default: []].append(item)
            }
        }
        var result: [HomeworkSection] = []
        if !overdue.isEmpty {
            result.append(HomeworkSection(
                id: "overdue",
                title: "Overdue",
                detail: overdue.count == 1 ? "1 past due" : "\(overdue.count) past due",
                date: nil,
                overdue: true,
                attention: false,
                items: overdue
            ))
        }
        for day in byDay.keys.sorted() {
            result.append(
                HomeworkSection(
                    id: "day-\(day.timeIntervalSince1970)",
                    title: Format.relativeDay(day),
                    detail: Format.shortDay(day),
                    date: day,
                    overdue: false,
                    attention: false,
                    items: byDay[day] ?? []
                )
            )
        }
        if !undated.isEmpty {
            result.append(HomeworkSection(
                id: "undated",
                title: "No due date",
                detail: "Whenever you're ready",
                date: nil,
                overdue: false,
                attention: false,
                items: undated
            ))
        }
        return result
    }

    private var sections: [HomeworkSection] {
        let featured = upNext?.id
        return grouped(filtered.filter { $0.id != featured })
    }

    @ViewBuilder
    private var content: some View {
        if model.loading && model.lastUpdated == nil && model.homework.allSatisfy(\.done) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Checking Canvas for what’s ahead…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
                SkeletonBlocks(count: 5)
            }
        } else if filtered.isEmpty {
            EmptyState(icon: emptyIcon, title: emptyTitle, message: emptyMessage) {
                if hasNarrowing {
                    Button("Show everything") {
                        withAnimation(Motion.spring) {
                            query = ""
                            filter = .all
                            courseFilter = nil
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle(expand: false))
                } else if model.error != nil {
                    Button("Try again") {
                        Task { await model.refresh() }
                    }
                    .buttonStyle(PrimaryButtonStyle(expand: false))
                }
            }
            .transition(.opacity)
        } else {
            let list = sections
            VStack(alignment: .leading, spacing: wide ? 48 : 40) {
                if let next = upNext {
                    UpNextAssignment(item: next, tint: model.tint(courseId: next.courseId)) { detail = next }
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
                ForEach(Array(list.enumerated()), id: \.element.id) { index, section in
                    SectionBlock(section: section, wide: wide) { detail = $0 }
                        .reveal(index)
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
            }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasNarrowing: Bool {
        !trimmedQuery.isEmpty || filter != .all || courseFilter != nil
    }

    private var emptyIcon: String {
        if !trimmedQuery.isEmpty { return "magnifyingglass" }
        if courseFilter != nil { return "books.vertical" }
        switch filter {
        case .missing: return "checkmark.seal"
        case .done: return "checkmark.circle"
        case .today: return "sun.max"
        case .week: return "calendar"
        case .all: return "sparkles"
        }
    }

    private var emptyTitle: String {
        if !trimmedQuery.isEmpty { return "No matches" }
        if courseFilter != nil { return "Nothing for this class" }
        switch filter {
        case .missing: return "Nothing missing"
        case .done: return "None marked done"
        case .today: return "Nothing due today"
        case .week: return "Nothing this week"
        case .all: return "All caught up"
        }
    }

    private var emptyMessage: String {
        if !trimmedQuery.isEmpty { return "Nothing in this list matches that title or class. Show everything to look again." }
        if courseFilter != nil { return "This class has nothing in the current list. Show everything to see the other classes." }
        switch filter {
        case .missing: return "Every assignment Canvas tracks has been turned in."
        case .done: return "Assignments you mark complete show up here, and you can reopen them."
        case .today: return "Nothing on the list is due today."
        case .week: return "Nothing is due in the next 7 days."
        case .all: return "Nothing is due in the next two weeks. Enjoy the breathing room."
        }
    }
}

private struct SectionBlock: View {
    let section: HomeworkSection
    let wide: Bool
    let onOpen: (HomeworkItem) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        if wide {
            HStack(alignment: .top, spacing: 32) {
                DateBadge(section: section)
                    .frame(width: 96, alignment: .leading)
                    .padding(.top, 2)
                cards
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                dayHeading
                cards
            }
        }
    }

    private var dayHeading: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(section.title)
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .foregroundStyle(section.overdue ? DaybookColor.clay : DaybookColor.ink)
            Text(section.detail)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
            Spacer()
            Text("\(section.items.count)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(DaybookColor.faint)
        }
    }

    private var cards: some View {
        VStack(spacing: 8) {
            ForEach(section.items) { item in
                HomeworkCard(item: item, tint: model.tint(courseId: item.courseId), onOpen: { onOpen(item) })
            }
        }
    }
}

private struct DateBadge: View {
    let section: HomeworkSection

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let date = section.date {
                let today = Calendar.current.isDateInToday(date)
                Eyebrow(text: date.formatted(.dateTime.weekday(.abbreviated)), color: today ? DaybookColor.clay : DaybookColor.muted)
                Text(date.formatted(.dateTime.day()))
                    .font(.system(size: 42, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text(caption(for: date))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(today ? DaybookColor.clay : DaybookColor.muted)
            } else {
                Image(systemName: section.overdue ? "exclamationmark.circle.fill" : "tray")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(section.overdue ? DaybookColor.clay : DaybookColor.muted)
                    .padding(.bottom, 6)
                Text(section.title)
                    .font(.system(size: 19, weight: .semibold, design: .serif))
                    .foregroundStyle(section.overdue ? DaybookColor.clay : DaybookColor.ink)
                Text(section.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(DaybookColor.muted)
            }
        }
    }

    private func caption(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.month(.wide))
    }
}

private struct HomeworkCard: View {
    let item: HomeworkItem
    let tint: Color
    let onOpen: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    private var live: HomeworkItem {
        model.homework.first { $0.id == item.id } ?? item
    }

    private var pending: Bool { model.pendingComplete.contains(item.id) }

    var body: some View {
        TimelineView(.everyMinute) { context in
            card(now: context.date)
        }
    }

    private func card(now: Date) -> some View {
        HStack(alignment: .center, spacing: 4) {
            completeButton
            Button(action: onOpen) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(live.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(live.done ? DaybookColor.muted : DaybookColor.ink)
                                .strikethrough(live.done, color: DaybookColor.faint)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            statusMark(now: now)
                        }
                        supportingLine
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DaybookColor.faint)
                }
                .padding(.vertical, 16)
                .padding(.trailing, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(live.title), \(live.course), \(live.statusLabel), \(Format.dueDetail(live.due))")
        }
        .padding(.leading, 8)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(live.done ? DaybookColor.moss.opacity(0.14) : Color.clear)
        }
        .overlay(alignment: .leading) {
            Capsule()
                .fill(rail(now: now))
                .frame(width: 3)
                .padding(.vertical, 16)
                .padding(.leading, 8)
        }
        .card(lifted: hovering && !reduceMotion)
        .offset(y: hovering && !reduceMotion ? -2 : 0)
        .animation(Motion.allowed(reduceMotion), value: live.done)
        .onHover { inside in
            withAnimation(Motion.allowed(reduceMotion)) { hovering = inside }
        }
    }

    private var supportingLine: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(live.course)
                .lineLimit(1)
            Text("·")
            Text(Format.due(live.due))
                .lineLimit(1)
            if let points = Format.points(live.points) {
                Text("·")
                Text(points)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(DaybookColor.muted)
    }

    private var isOverdue: Bool {
        guard let due = live.due, !live.done else { return false }
        return due < Calendar.current.startOfDay(for: Date())
    }

    private var isToday: Bool {
        guard let due = live.due, !live.done else { return false }
        return Calendar.current.isDateInToday(due)
    }

    private func needsLook(now: Date) -> Bool {
        if live.done { return false }
        if live.missing || isOverdue || isToday { return true }
        guard let due = live.due else { return false }
        let seconds = due.timeIntervalSince(now)
        return seconds > 0 && seconds < 6 * 3600
    }

    private func rail(now: Date) -> Color {
        if live.done { return DaybookColor.moss }
        if needsLook(now: now) { return DaybookColor.clay }
        return tint
    }

    @ViewBuilder
    private func statusMark(now: Date) -> some View {
        if live.missing {
            Tag(text: "Missing", color: DaybookColor.clay)
        } else if live.done {
            Tag(text: "Complete", color: DaybookColor.moss)
        } else if isOverdue {
            Tag(text: "Overdue", color: DaybookColor.clay)
        } else if let chip = Format.countdown(to: live.due, now: now), chip.urgent {
            Tag(text: chip.text, color: DaybookColor.clay)
        }
    }

    private var completeButton: some View {
        Button {
            Task { await model.setDone(live, !live.done) }
        } label: {
            Group {
                if pending {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    DrawnCheck(done: live.done)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pending || live.plannableId == nil)
        .opacity(live.plannableId == nil ? 0.35 : 1)
        .accessibilityLabel(live.done ? "Reopen \(live.title)" : "Mark \(live.title) complete")
        .help(live.done ? "Reopen" : "Mark complete")
    }
}

private struct UpNextAssignment: View {
    let item: HomeworkItem
    let tint: Color
    let onOpen: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    private var live: HomeworkItem {
        model.homework.first { $0.id == item.id } ?? item
    }

    private var pending: Bool { model.pendingComplete.contains(item.id) }

    var body: some View {
        TimelineView(.everyMinute) { context in
            row(now: context.date)
        }
    }

    private func row(now: Date) -> some View {
        HStack(alignment: .center, spacing: 4) {
            completeButton
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Up next")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                    Text(live.title)
                        .font(.system(size: 22, weight: .semibold, design: .serif))
                        .foregroundStyle(DaybookColor.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if dueSoon(now) {
                            PulseDot(color: DaybookColor.clay, size: 6)
                        } else {
                            Circle()
                                .fill(tint)
                                .frame(width: 6, height: 6)
                        }
                        Text(live.course)
                            .lineLimit(1)
                        Text("·")
                        Text(dueLabel)
                            .foregroundStyle(needsLook(now) ? DaybookColor.clay : DaybookColor.muted)
                            .lineLimit(1)
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(DaybookColor.muted)
                }
                .padding(.vertical, 20)
                .padding(.trailing, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 8)
        .overlay(alignment: .leading) {
            Capsule()
                .fill(needsLook(now) ? DaybookColor.clay : tint)
                .frame(width: 3)
                .padding(.vertical, 18)
                .padding(.leading, 8)
        }
        .card(lifted: hovering && !reduceMotion)
        .offset(y: hovering && !reduceMotion ? -2 : 0)
        .onHover { inside in
            withAnimation(Motion.allowed(reduceMotion)) { hovering = inside }
        }
        .accessibilityElement(children: .contain)
    }

    private var dueLabel: String {
        if live.missing { return "Missing · \(Format.due(live.due))" }
        return Format.due(live.due)
    }

    private func dueSoon(_ now: Date) -> Bool {
        guard let due = live.due, !live.done, !live.missing else { return false }
        let seconds = due.timeIntervalSince(now)
        return seconds > 0 && seconds < 6 * 3600
    }

    private func needsLook(_ now: Date) -> Bool {
        if live.missing { return true }
        guard let due = live.due else { return false }
        if due < Calendar.current.startOfDay(for: now) { return true }
        if Calendar.current.isDate(due, inSameDayAs: now) { return true }
        return dueSoon(now)
    }

    private var completeButton: some View {
        Button {
            Task { await model.setDone(live, !live.done) }
        } label: {
            Group {
                if pending {
                    ProgressView().controlSize(.small)
                } else {
                    DrawnCheck(done: live.done)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pending || live.plannableId == nil)
        .opacity(live.plannableId == nil ? 0.35 : 1)
        .accessibilityLabel(live.done ? "Reopen \(live.title)" : "Mark \(live.title) complete")
    }
}

private struct HomeworkDetail: View {
    let itemID: String
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var item: HomeworkItem? {
        model.homework.first { $0.id == itemID }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        Group {
            if let item {
                detail(item)
            }
        }
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 8)
        .onAppear {
            if reduceMotion {
                shown = true
            } else {
                withAnimation(.easeOut(duration: 0.2)) { shown = true }
            }
        }
        .background(DaybookColor.paper)
        .presentationBackground(DaybookColor.paper)
        #if os(iOS)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #else
        .frame(width: 460)
        .frame(minHeight: 320)
        #endif
    }

    private func detail(_ item: HomeworkItem) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.course)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(model.tint(courseId: item.courseId))
                        .lineLimit(1)
                    Text(item.title)
                        .font(.system(size: 26, weight: .semibold, design: .serif))
                        .foregroundStyle(DaybookColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                CircleIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityLabel("Close")
            }
            VStack(alignment: .leading, spacing: 12) {
                fact(icon: "graduationcap", label: "Class", value: item.course)
                fact(icon: "clock", label: "Due", value: Format.dueDetail(item.due))
                fact(icon: "star", label: "Points", value: Format.points(item.points) ?? "No points")
                fact(icon: "checkmark.circle", label: "Status", value: item.statusLabel, valueColor: statusColor(item))
            }
            HStack(spacing: 12) {
                Button(item.done ? "Reopen" : "Mark complete") {
                    Task { await model.setDone(item, !item.done) }
                }
                .buttonStyle(PrimaryButtonStyle(expand: false))
                .disabled(model.pendingComplete.contains(item.id) || item.plannableId == nil)
                if let url = item.url {
                    Button("Open in Canvas") { openURL(url) }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.clay)
                }
            }
            if item.plannableId == nil {
                Text("Canvas didn't include an id for this assignment, so it can only be opened in Canvas.")
                    .font(.system(size: 13))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func statusColor(_ item: HomeworkItem) -> Color {
        if item.done { return DaybookColor.moss }
        if item.missing { return DaybookColor.clay }
        if let due = item.due, due < Calendar.current.startOfDay(for: Date()) { return DaybookColor.clay }
        return DaybookColor.ink
    }

    private func fact(icon: String, label: String, value: String, valueColor: Color = DaybookColor.ink) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DaybookColor.muted)
                .frame(width: 18)
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DaybookColor.muted)
                .frame(width: 58, alignment: .leading)
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(valueColor)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

