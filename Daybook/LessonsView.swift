import SwiftUI

struct LessonsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var forward = true
    @State private var width: CGFloat = 0
    @State private var expanded: Set<String> = []

    private var wide: Bool { width > 860 }
    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    private var days: [Date] {
        (-14...21).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    private var plan: [DayClass] { model.dayPlan(on: day) }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, wide ? 36 : 20)
                .padding(.top, wide ? 28 : 10)
                .padding(.bottom, 16)
            DayStrip(days: days, selected: day, marks: marks(for:), select: select)
                .padding(.horizontal, wide ? 16 : 0)
                .padding(.bottom, 14)
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
            content
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { await model.loadCalendar() }
        .task(id: noteKey) {
            await model.loadLessonNotes(for: model.lessons(on: day))
        }
    }

    private var noteKey: String {
        let ids = model.lessons(on: day).map(\.id).joined(separator: ",")
        return "\(day.timeIntervalSince1970)-\(ids)"
    }

    private var header: some View {
        Group {
            if wide {
                HStack(alignment: .bottom, spacing: 16) {
                    titleBlock
                    Spacer(minLength: 16)
                    controls
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        titleBlock
                        Spacer(minLength: 12)
                        #if os(iOS)
                        AccountMenu()
                        #endif
                    }
                    HStack(spacing: 10) {
                        Spacer(minLength: 0)
                        controls
                    }
                }
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Eyebrow(text: eyebrow, color: day == today ? DaybookColor.gold : DaybookColor.muted)
                Tag(text: "Beta", color: DaybookColor.gold)
            }
            Text(Format.longDay(day))
                .font(.system(size: wide ? 40 : 32, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
                .contentTransition(.interpolate)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(summary)
                .font(.system(size: 14.5))
                .foregroundStyle(DaybookColor.muted)
                .contentTransition(.opacity)
        }
    }

    private var eyebrow: String {
        let offset = Calendar.current.dateComponents([.day], from: today, to: day).day ?? 0
        switch offset {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case let value where value > 1: return "In \(value) days"
        default: return "\(-offset) days ago"
        }
    }

    private var summary: String {
        let count = plan.count
        if count == 0 { return "No classes on this day" }
        return count == 1 ? "1 class" : "\(count) classes"
    }

    private var controls: some View {
        HStack(spacing: 10) {
            CircleIconButton(systemName: "chevron.left") { shift(-1) }
                .disabled(day <= (days.first ?? today))
                .keyboardShortcut(.leftArrow, modifiers: .command)
            CapsuleButton(title: "Today", action: { select(today) }, highlighted: day != today)
                .keyboardShortcut("t", modifiers: .command)
            CircleIconButton(systemName: "chevron.right") { shift(1) }
                .disabled(day >= (days.last ?? today))
                .keyboardShortcut(.rightArrow, modifiers: .command)
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.loading && model.lastUpdated == nil {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Loading classes…")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                    SkeletonBlocks(count: 3, height: 110)
                }
                .padding(.horizontal, wide ? 36 : 20)
                .padding(.vertical, 22)
                .frame(maxWidth: wide ? 820 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        } else if plan.isEmpty {
            empty
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(plan.enumerated()), id: \.element.id) { index, row in
                        courseBlock(row)
                            .reveal(index)
                    }
                }
                .padding(.horizontal, wide ? 36 : 20)
                .padding(.vertical, 22)
                .frame(maxWidth: wide ? 820 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .id(day)
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .offset(x: forward ? 12 : -12)),
                    removal: .opacity.combined(with: .offset(x: forward ? -8 : 8))
                )
            )
        }
    }

    private var empty: some View {
        ScrollView {
            EmptyState(icon: emptyIcon, title: emptyTitle, message: emptyDetail) {
                switch model.calendarAccess {
                case .unknown:
                    Button("Allow calendar access") {
                        Task { await model.allowCalendar() }
                    }
                    .buttonStyle(PrimaryButtonStyle(expand: false))
                case .denied:
                    if let url = DaybookCopy.calendarSettingsURL {
                        Button("Open Settings") { openURL(url) }
                            .buttonStyle(PrimaryButtonStyle(expand: false))
                    }
                case .allowed:
                    EmptyView()
                }
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyIcon: String {
        switch model.calendarAccess {
        case .unknown: "calendar.badge.plus"
        case .denied: "calendar.badge.exclamationmark"
        case .allowed: "book.closed"
        }
    }

    private var emptyTitle: String {
        switch model.calendarAccess {
        case .unknown: "Bring in your calendar"
        case .denied: "Calendar access is off"
        case .allowed: "No classes on this day"
        }
    }

    private var emptyDetail: String {
        switch model.calendarAccess {
        case .unknown:
            "Daybook lists the classes that meet from the calendars already on this \(DaybookCopy.deviceName). A Canvas page that names its date still shows up on its own."
        case .denied:
            "Turn it on in \(DaybookCopy.calendarPrivacy), then come back. A Canvas page that names its date still shows up here."
        case .allowed:
            "Nothing on the calendar matches a class, and no Canvas page names this day. Homework and grades still come straight from Canvas."
        }
    }

    private func courseBlock(_ row: DayClass) -> some View {
        let tint = model.tint(courseId: row.courseId)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(row.course)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if let start = row.start, let end = row.end {
                    Text(Format.timeRange(start, end))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                        .monospacedDigit()
                }
            }
            if row.lessons.isEmpty {
                Text("No page posted for this class.")
                    .font(.system(size: 14.5))
                    .foregroundStyle(DaybookColor.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .card()
            } else {
                ForEach(row.lessons) { lesson in
                    lessonCard(lesson, tint: tint)
                }
            }
        }
    }

    private func lessonCard(_ lesson: ClassLesson, tint: Color) -> some View {
        let note = model.lessonNotes[lesson.id]
        let topic = note.flatMap { LessonText.topic(in: $0, title: lesson.title) }
        let body = note.map { LessonText.body(in: $0, dropping: topic) } ?? ""
        let open = expanded.contains(lesson.id)
        return VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: lesson.moduleName, color: tint)
            Text(topic ?? lesson.title)
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if topic != nil {
                Text(lesson.title)
                    .font(.system(size: 13))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if lesson.pageURL != nil {
                if note == nil {
                    ProgressView()
                        .controlSize(.small)
                } else if !body.isEmpty {
                    Text(body)
                        .font(.system(size: 14.5))
                        .foregroundStyle(DaybookColor.ink.opacity(0.9))
                        .lineSpacing(3)
                        .lineLimit(open ? nil : 10)
                        .fixedSize(horizontal: false, vertical: true)
                    if body.count > 360 {
                        Button(open ? "Show less" : "Show the rest") {
                            withAnimation(Motion.settle) {
                                if open { expanded.remove(lesson.id) } else { expanded.insert(lesson.id) }
                            }
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                    }
                }
            }
            if !lesson.materials.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(lesson.materials) { material in
                        Button {
                            if let url = material.url { openURL(url) }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "doc")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(tint)
                                Text(material.title)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(DaybookColor.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(material.url == nil)
                    }
                }
            }
            if let url = lesson.url {
                Button("Open in Canvas") { openURL(url) }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func marks(for date: Date) -> [Color] {
        model.dayPlan(on: date).prefix(3).map { model.tint(courseId: $0.courseId) }
    }

    private func select(_ date: Date) {
        guard date != day else { return }
        forward = date > day
        withAnimation(Motion.settle) {
            day = date
        }
    }

    private func shift(_ amount: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: amount, to: day),
              let first = days.first, let last = days.last,
              next >= first, next <= last else { return }
        select(next)
    }
}

private struct DayStrip: View {
    let days: [Date]
    let selected: Date
    let marks: (Date) -> [Color]
    let select: (Date) -> Void
    @Namespace private var namespace

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(days, id: \.self) { date in
                        cell(date)
                            .id(date)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
            }
            .onAppear {
                proxy.scrollTo(selected, anchor: .center)
            }
            .onChange(of: selected) { _, value in
                withAnimation(Motion.settle) {
                    proxy.scrollTo(value, anchor: .center)
                }
            }
        }
    }

    private func cell(_ date: Date) -> some View {
        let calendar = Calendar.current
        let isSelected = calendar.isDate(date, inSameDayAs: selected)
        let isToday = calendar.isDateInToday(date)
        let dots = marks(date)
        return Button {
            select(date)
        } label: {
            VStack(spacing: 6) {
                Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(isSelected ? DaybookColor.paper.opacity(0.7) : DaybookColor.muted)
                Text(date.formatted(.dateTime.day()))
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? DaybookColor.paper : (isToday ? DaybookColor.gold : DaybookColor.ink))
                HStack(spacing: 3) {
                    ForEach(Array(dots.enumerated()), id: \.offset) { _, color in
                        Circle()
                            .fill(isSelected ? DaybookColor.paper.opacity(0.85) : color)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(width: 52, height: 74)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(DaybookColor.ink)
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
                        .matchedGeometryEffect(id: "lesson-day", in: namespace)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(DaybookColor.gold.opacity(0.45), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.93))
    }
}
