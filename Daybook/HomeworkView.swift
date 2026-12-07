import SwiftUI

private enum HomeworkFilter: Hashable {
    case all, week, missing
}

private struct HomeworkSection: Identifiable {
    let id: String
    let title: String
    let detail: String
    let date: Date?
    let overdue: Bool
    let items: [HomeworkItem]
}

struct HomeworkView: View {
    @Environment(AppModel.self) private var model
    @State private var filter: HomeworkFilter = .all
    @State private var courseFilter: Int?
    @State private var width: CGFloat = 0

    private var wide: Bool { width > 760 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                stats
                controls
                if let error = model.error {
                    Banner(text: error)
                        .transition(.opacity)
                }
                content
            }
            .padding(.horizontal, wide ? 44 : 20)
            .padding(.top, wide ? 30 : 10)
            .padding(.bottom, 56)
            .frame(maxWidth: 1060, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .refreshable { await model.refresh() }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: Format.longDay(Date()))
                Text(model.firstName.map { "\(Format.greeting()), \($0)" } ?? Format.greeting())
                    .font(.system(size: wide ? 40 : 32, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(summary)
                    .font(.system(size: 15))
                    .foregroundStyle(DaybookColor.muted)
                    .contentTransition(.opacity)
            }
            Spacer(minLength: 12)
            #if os(iOS)
            AccountMenu()
            #endif
        }
    }

    private var summary: String {
        let calendar = Calendar.current
        let today = model.homework.filter { item in item.due.map(calendar.isDateInToday) ?? false }.count
        let tomorrow = model.homework.filter { item in item.due.map(calendar.isDateInTomorrow) ?? false }.count
        var parts: [String] = []
        if today > 0 { parts.append("\(today) due today") }
        if tomorrow > 0 { parts.append("\(tomorrow) due tomorrow") }
        if model.missingCount > 0 { parts.append("\(model.missingCount) missing") }
        if parts.isEmpty { return model.loading ? "Checking Canvas…" : "You’re all caught up." }
        return parts.joined(separator: " · ")
    }

    private var weekCount: Int {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
        return model.homework.filter { item in
            guard let due = item.due else { return false }
            return due >= start && due < end && !item.missing
        }.count
    }

    private var todayCount: Int {
        model.homework.filter { item in
            item.due.map(Calendar.current.isDateInToday) ?? false
        }.count
    }

    private var stats: some View {
        HStack(spacing: 12) {
            StatTile(value: todayCount, label: "Due today", icon: "sun.max.fill", tint: DaybookColor.gold, active: false) {
                setFilter(.all)
            }
            StatTile(value: weekCount, label: "This week", icon: "calendar", tint: DaybookColor.slate, active: filter == .week) {
                setFilter(filter == .week ? .all : .week)
            }
            StatTile(value: model.missingCount, label: "Missing", icon: "exclamationmark.circle.fill", tint: DaybookColor.clay, active: filter == .missing) {
                setFilter(filter == .missing ? .all : .missing)
            }
        }
    }

    private func setFilter(_ value: HomeworkFilter) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) { filter = value }
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                filterPicker
                Spacer(minLength: 12)
                courseMenu
            }
            VStack(alignment: .leading, spacing: 10) {
                filterPicker
                courseMenu
            }
        }
    }

    private var filterPicker: some View {
        PillPicker(
            options: [
                PillOption(value: HomeworkFilter.all, label: "All"),
                PillOption(value: HomeworkFilter.week, label: "This week"),
                PillOption(value: HomeworkFilter.missing, label: "Missing"),
            ],
            selection: $filter
        )
    }

    private var courseMenu: some View {
        Menu {
            Button("All classes") {
                withAnimation(Motion.spring) { courseFilter = nil }
            }
            Divider()
            ForEach(model.courses) { course in
                Button(course.name) {
                    withAnimation(Motion.spring) { courseFilter = course.id }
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
            .frame(height: 36)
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
        let start = Calendar.current.startOfDay(for: Date())
        let weekEnd = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
        return model.homework.filter { item in
            if let courseFilter, item.courseId != courseFilter { return false }
            switch filter {
            case .all:
                return true
            case .missing:
                return item.missing
            case .week:
                guard let due = item.due else { return false }
                return due >= start && due < weekEnd
            }
        }
    }

    private var sections: [HomeworkSection] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var overdue: [HomeworkItem] = []
        var undated: [HomeworkItem] = []
        var byDay: [Date: [HomeworkItem]] = [:]
        for item in filtered {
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
            result.append(HomeworkSection(id: "overdue", title: "Overdue", detail: "\(overdue.count) past due", date: nil, overdue: true, items: overdue))
        }
        for day in byDay.keys.sorted() {
            result.append(
                HomeworkSection(
                    id: "day-\(day.timeIntervalSince1970)",
                    title: Format.relativeDay(day),
                    detail: Format.shortDay(day),
                    date: day,
                    overdue: false,
                    items: byDay[day] ?? []
                )
            )
        }
        if !undated.isEmpty {
            result.append(HomeworkSection(id: "undated", title: "No due date", detail: "Whenever", date: nil, overdue: false, items: undated))
        }
        return result
    }

    @ViewBuilder
    private var content: some View {
        if model.loading && model.homework.isEmpty {
            SkeletonBlocks(count: 5)
        } else if filtered.isEmpty {
            EmptyState(
                icon: filter == .missing ? "checkmark.seal" : "sparkles",
                title: filter == .missing ? "Nothing missing" : "All caught up",
                message: filter == .missing
                    ? "Every assignment Canvas tracks has been turned in."
                    : "Nothing is due in the next two weeks. Enjoy the breathing room."
            )
            .transition(.opacity)
        } else {
            let list = sections
            VStack(alignment: .leading, spacing: wide ? 34 : 26) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, section in
                    SectionBlock(section: section, wide: wide, baseIndex: index * 2)
                        .transition(.opacity.combined(with: .offset(y: 10)))
                }
            }
        }
    }
}

private struct SectionBlock: View {
    let section: HomeworkSection
    let wide: Bool
    let baseIndex: Int
    @Environment(AppModel.self) private var model

    var body: some View {
        if wide {
            HStack(alignment: .top, spacing: 30) {
                DateBadge(section: section)
                    .frame(width: 96, alignment: .leading)
                    .padding(.top, 2)
                cards
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(section.title)
                        .font(.system(size: 20, weight: .semibold, design: .serif))
                        .foregroundStyle(section.overdue ? DaybookColor.clay : DaybookColor.ink)
                    Text(section.detail)
                        .font(.system(size: 13))
                        .foregroundStyle(DaybookColor.muted)
                    Spacer()
                    Text("\(section.items.count)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(DaybookColor.faint)
                }
                cards
            }
        }
    }

    private var cards: some View {
        VStack(spacing: 10) {
            ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                HomeworkCard(item: item, tint: model.tint(courseId: item.courseId))
                    .reveal(baseIndex + index)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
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
    @Environment(\.openURL) private var openURL
    @State private var hovering = false

    var body: some View {
        Button {
            if let url = item.url { openURL(url) }
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text(item.course)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(tint)
                            .lineLimit(1)
                        if item.missing {
                            Tag(text: "Missing", color: DaybookColor.clay)
                        }
                        TimelineView(.everyMinute) { context in
                            if let chip = Format.countdown(to: item.due, now: context.date) {
                                Tag(text: chip.text, color: chip.urgent ? DaybookColor.clay : DaybookColor.gold)
                            }
                        }
                    }
                    Text(item.title)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 14) {
                        Meta(icon: "clock", text: Format.due(item.due))
                        if let points = Format.points(item.points) {
                            Meta(icon: "star", text: points)
                        }
                    }
                }
                Spacer(minLength: 8)
                #if os(macOS)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(hovering ? DaybookColor.ink : DaybookColor.faint)
                    .frame(width: 28, height: 28)
                    .background(hovering ? DaybookColor.paper : Color.clear, in: Circle())
                #else
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DaybookColor.faint)
                #endif
            }
            .padding(.vertical, 15)
            .padding(.leading, 24)
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tint)
                    .frame(width: 4)
                    .padding(.vertical, 15)
                    .padding(.leading, 11)
            }
            .card(lifted: hovering)
            .offset(y: hovering ? -2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.985))
        .onHover { inside in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { hovering = inside }
        }
    }
}

private struct StatTile: View {
    let value: Int
    let label: String
    let icon: String
    let tint: Color
    let active: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center) {
                    Text("\(value)")
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.ink)
                        .contentTransition(.numericText())
                    Spacer(minLength: 4)
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(tint)
                        .frame(width: 30, height: 30)
                        .background(tint.opacity(0.13), in: Circle())
                }
                Text(label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(lifted: hovering)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(tint.opacity(active ? 0.6 : 0), lineWidth: 1.5)
            )
            .offset(y: hovering ? -2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.97))
        .onHover { inside in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { hovering = inside }
        }
        .animation(Motion.spring, value: value)
        .animation(Motion.spring, value: active)
    }
}
