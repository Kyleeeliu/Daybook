import SwiftUI

struct ScheduleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var day = Calendar.current.startOfDay(for: Date())
    @State private var forward = true
    @State private var width: CGFloat = 0

    private var wide: Bool { width > 900 }

    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    private var days: [Date] {
        (0..<14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, DaybookLayout.inset(width))
                .padding(.top, wide ? 28 : 10)
                .padding(.bottom, 16)
            if model.calendarAccess == .allowed {
                DayStrip(days: days, selected: day, marks: marks(for:), select: select)
                    .padding(.horizontal, wide ? 16 : 0)
                    .padding(.bottom, 14)
            }
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
            content
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { await model.loadCalendar() }
    }

    private var header: some View {
        let timed = model.events(on: day).timed
        return Group {
            if wide {
                HStack(alignment: .bottom, spacing: 16) {
                    titleBlock(timed)
                    Spacer(minLength: 16)
                    if model.calendarAccess == .allowed {
                        controls
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        titleBlock(timed)
                        Spacer(minLength: 12)
                        #if os(iOS)
                        AccountMenu()
                        #endif
                    }
                    if model.calendarAccess == .allowed {
                        HStack(spacing: 10) {
                            Spacer(minLength: 0)
                            CapsuleButton(title: "Today", action: { select(today) }, highlighted: day != today)
                        }
                    }
                }
            }
        }
    }

    private func titleBlock(_ timed: [ScheduleEvent]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: eyebrow, color: day == today ? DaybookColor.clay : DaybookColor.muted)
            Text(Format.longDay(day))
                .font(.system(size: DaybookLayout.title(width), weight: .semibold, design: .serif))
                .foregroundStyle(DaybookColor.ink)
                .contentTransition(.interpolate)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(summary(timed))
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
        default: return "In \(offset) days"
        }
    }

    private func summary(_ timed: [ScheduleEvent]) -> String {
        guard model.calendarAccess == .allowed else { return "Your calendars, hour by hour" }
        guard let first = timed.min(by: { $0.start < $1.start }),
              let last = timed.max(by: { $0.displayEnd < $1.displayEnd }) else {
            return "Nothing scheduled"
        }
        let noun = timed.count == 1 ? "event" : "events"
        return "\(timed.count) \(noun) · \(Format.time(first.start)) to \(Format.time(last.displayEnd))"
    }

    private var controls: some View {
        HStack(spacing: 10) {
            CircleIconButton(systemName: "chevron.left") { shift(-1) }
                .disabled(day <= today)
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
        switch model.calendarAccess {
        case .unknown:
            ScrollView {
                EmptyState(
                    icon: "calendar.badge.plus",
                    title: "Bring in your calendar",
                    message: "Daybook shows the calendars already on this \(DaybookCopy.deviceName), the same ones Calendar uses."
                ) {
                    Button("Allow calendar access") {
                        Task { await model.allowCalendar() }
                    }
                    .buttonStyle(PrimaryButtonStyle(expand: false))
                }
                .padding(.top, 30)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .denied:
            ScrollView {
                EmptyState(
                    icon: "calendar.badge.exclamationmark",
                    title: "Calendar access is off",
                    message: "Turn it on in \(DaybookCopy.calendarPrivacy), then come back here."
                ) {
                    if let url = DaybookCopy.calendarSettingsURL {
                        Button("Open Settings") { openURL(url) }
                            .buttonStyle(PrimaryButtonStyle(expand: false))
                    }
                }
                .padding(.top, 30)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .allowed:
            dayContent
        }
    }

    @ViewBuilder
    private var dayContent: some View {
        let split = model.events(on: day)
        let due = model.homework(dueOn: day)
        ZStack {
            Group {
                if wide {
                    HStack(alignment: .top, spacing: 0) {
                        DayTimeline(day: day, events: split.timed, hourHeight: 78, tint: model.tint(for:)) {
                            EmptyView()
                        }
                        Rectangle()
                            .fill(DaybookColor.line)
                            .frame(width: 1)
                        ScheduleRail(timed: split.timed, allDay: split.allDay, due: due)
                            .frame(width: 310)
                    }
                } else {
                    DayTimeline(day: day, events: split.timed, hourHeight: 68, tint: model.tint(for:)) {
                        if !due.isEmpty || !split.allDay.isEmpty {
                            VStack(spacing: 12) {
                                if !split.allDay.isEmpty { AllDayCard(events: split.allDay) }
                                if !due.isEmpty { DueCard(items: due) }
                            }
                        }
                    }
                }
            }
            .id(day)
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .offset(x: forward ? 12 : -12)),
                    removal: .opacity.combined(with: .offset(x: forward ? -8 : 8))
                )
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .simultaneousGesture(swipe)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) * 1.5, abs(dx) > 60 else { return }
                shift(dx < 0 ? 1 : -1)
            }
    }

    private func marks(for date: Date) -> [Color] {
        model.events(on: date).timed.prefix(3).map(model.tint(for:))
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
                    .foregroundStyle(isSelected ? DaybookColor.paper : (isToday ? DaybookColor.clay : DaybookColor.ink))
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
                        .matchedGeometryEffect(id: "day", in: namespace)
                } else if isToday {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(DaybookColor.clay.opacity(0.35), lineWidth: 1)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.93))
    }
}

private struct ScheduleRail: View {
    let timed: [ScheduleEvent]
    let allDay: [ScheduleEvent]
    let due: [HomeworkItem]
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GlanceCard(timed: timed)
                    .reveal(0)
                if !allDay.isEmpty {
                    AllDayCard(events: allDay)
                        .reveal(1)
                }
                DueCard(items: due)
                    .reveal(2)
            }
            .padding(20)
        }
        .background(DaybookColor.sidebar.opacity(0.45))
    }
}

private struct GlanceCard: View {
    let timed: [ScheduleEvent]
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Eyebrow(text: "At a glance")
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(timed.count)")
                    .font(.system(size: 42, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(DaybookColor.ink)
                    .contentTransition(.numericText())
                Text(timed.count == 1 ? "event" : "events")
                    .font(.system(size: 14))
                    .foregroundStyle(DaybookColor.muted)
            }
            DayBar(events: timed, tint: model.tint(for:))
            if let first = timed.min(by: { $0.start < $1.start }),
               let last = timed.max(by: { $0.displayEnd < $1.displayEnd }) {
                VStack(spacing: 10) {
                    GlanceRow(icon: "sunrise.fill", label: "First", value: Format.time(first.start))
                    GlanceRow(icon: "sunset.fill", label: "Last ends", value: Format.time(last.displayEnd))
                    GlanceRow(icon: "hourglass", label: "Scheduled", value: Format.duration(timed.reduce(0) { $0 + $1.displayEnd.timeIntervalSince($1.start) }))
                }
            } else {
                Text("A free day.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(DaybookColor.muted)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct DayBar: View {
    let events: [ScheduleEvent]
    let tint: (ScheduleEvent) -> Color

    var body: some View {
        GeometryReader { geo in
            let startHour = 7.0
            let span = 15.0
            ZStack(alignment: .leading) {
                Capsule().fill(DaybookColor.line.opacity(0.7))
                ForEach(events) { event in
                    let dayStart = Calendar.current.startOfDay(for: event.start)
                    let from = event.start.timeIntervalSince(dayStart) / 3600
                    let to = event.displayEnd.timeIntervalSince(dayStart) / 3600
                    let x = max(0, (from - startHour) / span) * geo.size.width
                    let w = max(3, (min(to, startHour + span) - max(from, startHour)) / span * geo.size.width)
                    Capsule()
                        .fill(tint(event))
                        .frame(width: w)
                        .offset(x: x)
                }
            }
        }
        .frame(height: 8)
    }
}

private struct GlanceRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DaybookColor.muted)
                .frame(width: 18)
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(DaybookColor.ink)
        }
    }
}

private struct DueCard: View {
    let items: [HomeworkItem]
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Eyebrow(text: "Due this day")
                Spacer()
                Text("\(items.count)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(DaybookColor.faint)
            }
            if items.isEmpty {
                Text("Nothing from Canvas.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(DaybookColor.muted)
            }
            ForEach(items) { item in
                Button {
                    if let url = item.url { openURL(url) }
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Capsule()
                            .fill(item.missing ? DaybookColor.clay : model.tint(courseId: item.courseId))
                            .frame(width: 3, height: 36)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(DaybookColor.ink)
                                .multilineTextAlignment(.leading)
                                .lineLimit(2)
                            Text(item.course)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(model.tint(courseId: item.courseId))
                                .lineLimit(1)
                            Text(item.due.map(Format.time) ?? "No due time")
                                .font(.system(size: 12.5))
                                .foregroundStyle(DaybookColor.muted)
                        }
                        Spacer(minLength: 0)
                        if item.missing {
                            Tag(text: "Missing", color: DaybookColor.clay)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle(scale: 0.98))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct AllDayCard: View {
    let events: [ScheduleEvent]
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "All day")
            ForEach(events) { event in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(model.tint(for: event))
                        .frame(width: 3, height: 18)
                    Text(event.displayTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}
