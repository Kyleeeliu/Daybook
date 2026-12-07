import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case homework, grades, lessons, schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .homework: "Homework"
        case .grades: "Grades"
        case .lessons: "Lessons"
        case .schedule: "Schedule"
        }
    }

    var icon: String {
        switch self {
        case .homework: "checklist"
        case .grades: "chart.bar.fill"
        case .lessons: "book.closed.fill"
        case .schedule: "calendar"
        }
    }

    var tint: Color {
        switch self {
        case .homework: DaybookColor.clay
        case .grades: DaybookColor.moss
        case .lessons: DaybookColor.gold
        case .schedule: DaybookColor.slate
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .homework: "1"
        case .grades: "2"
        case .lessons: "3"
        case .schedule: "4"
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            DaybookColor.paper.ignoresSafeArea()
            if model.connected {
                AppShell()
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                ConnectView()
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.6, dampingFraction: 0.88), value: model.connected)
        .task { model.bootstrap() }
    }
}

struct PageView: View {
    let page: Page

    var body: some View {
        switch page {
        case .homework: HomeworkView()
        case .grades: GradesView()
        case .lessons: LessonsView()
        case .schedule: ScheduleView()
        }
    }
}

private struct AppShell: View {
    var body: some View {
        #if os(macOS)
        MacShell()
        #else
        PhoneShell()
        #endif
    }
}

#if os(iOS)
private struct PhoneShell: View {
    @State private var page: Page = .homework

    var body: some View {
        TabView(selection: $page) {
            ForEach(Page.allCases) { item in
                PageView(page: item)
                    .tag(item)
                    .tabItem { Label(item == .lessons ? "Lessons Beta" : item.title, systemImage: item.icon) }
            }
        }
    }
}
#endif

#if os(macOS)
private struct MacShell: View {
    @State private var page: Page = .homework

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(page: $page)
                .frame(width: 244)
            Rectangle()
                .fill(DaybookColor.line)
                .frame(width: 1)
                .ignoresSafeArea()
            ZStack {
                PageView(page: page)
                    .id(page)
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .offset(y: 14)),
                            removal: .opacity
                        )
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
    }
}

private struct Sidebar: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    @Namespace private var selection
    @State private var hovered: Page?
    @State private var showOwnership = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 30)

            Eyebrow(text: "Menu", color: DaybookColor.faint)
                .padding(.horizontal, 22)
                .padding(.bottom, 8)

            VStack(spacing: 3) {
                ForEach(Page.allCases) { item in
                    navItem(item)
                }
            }
            .padding(.horizontal, 12)

            if let next = model.nextEvent {
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Coming up", color: DaybookColor.faint)
                        .padding(.horizontal, 8)
                    UpNextCard(event: next, tint: model.tint(for: next))
                }
                .padding(.horizontal, 14)
                .padding(.top, 30)
                .transition(.opacity.combined(with: .offset(y: 8)))
            }

            Spacer(minLength: 20)

            footer
                .padding(12)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DaybookColor.sidebar.ignoresSafeArea())
        .animation(Motion.spring, value: model.nextEvent?.id)
    }

    private var brand: some View {
        HStack(spacing: 12) {
            LogoMark(size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("Daybook")
                    .font(.system(size: 21, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text(Format.shortDay(Date()))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
            }
        }
    }

    private func navItem(_ item: Page) -> some View {
        let selected = page == item
        return Button {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                page = item
            }
        } label: {
            HStack(spacing: 11) {
                Image(systemName: item.icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : DaybookColor.muted)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selected ? item.tint : DaybookColor.ink.opacity(0.05))
                    )
                Text(item.title)
                    .font(.system(size: 13.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? DaybookColor.ink : DaybookColor.muted)
                if item == .lessons {
                    Tag(text: "Beta", color: DaybookColor.gold)
                }
                Spacer(minLength: 4)
                if let badge = badge(for: item) {
                    Text(badge.text)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(badge.alert ? Color.white : DaybookColor.muted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(badge.alert ? DaybookColor.clay : DaybookColor.ink.opacity(0.07)))
                        .contentTransition(.numericText())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(DaybookColor.raised)
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                        .matchedGeometryEffect(id: "selection", in: selection)
                } else if hovered == item {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(DaybookColor.ink.opacity(0.045))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.98))
        .keyboardShortcut(item.shortcut, modifiers: .command)
        .onHover { inside in
            withAnimation(Motion.hover) {
                if inside {
                    hovered = item
                } else if hovered == item {
                    hovered = nil
                }
            }
        }
    }

    private func badge(for item: Page) -> (text: String, alert: Bool)? {
        switch item {
        case .homework:
            return model.homework.isEmpty ? nil : ("\(model.homework.count)", model.missingCount > 0)
        case .grades:
            return nil
        case .lessons:
            let count = model.dayPlan(on: Date()).count
            return count == 0 ? nil : ("\(count)", false)
        case .schedule:
            let now = Date()
            let left = model.events(on: now).timed.filter { $0.end > now }.count
            return left == 0 ? nil : ("\(left)", false)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Avatar(name: model.userName, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(model.userName ?? "Canvas")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(1)
                TimelineView(.everyMinute) { context in
                    Text(updatedText(now: context.date))
                        .font(.system(size: 11))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Button {
                Task { await model.refresh() }
            } label: {
                ZStack {
                    if model.loading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .frame(width: 28, height: 28)
                .foregroundStyle(DaybookColor.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.88))
            .help("Refresh (⌘R)")
            .disabled(model.loading)
            Menu {
                Button("About Daybook") { showOwnership = true }
                Button("Sign out", role: .destructive) { model.disconnect() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .foregroundStyle(DaybookColor.muted)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(10)
        .background(DaybookColor.raised.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(DaybookColor.line)
        )
        .sheet(isPresented: $showOwnership) {
            OwnershipNotice()
        }
    }

    private func updatedText(now: Date) -> String {
        guard let last = model.lastUpdated else { return model.loading ? "Syncing…" : "Not synced" }
        if model.loading { return "Syncing…" }
        let minutes = Int(now.timeIntervalSince(last) / 60)
        if minutes < 1 { return "Synced now" }
        if minutes < 60 { return "Synced \(minutes)m ago" }
        return "Synced \(minutes / 60)h ago"
    }
}

private struct UpNextCard: View {
    let event: ScheduleEvent
    let tint: Color

    var body: some View {
        TimelineView(.everyMinute) { context in
            let live = event.start <= context.date && event.end > context.date
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    if live {
                        PulseDot(color: DaybookColor.now, size: 6)
                    } else {
                        Circle().fill(tint).frame(width: 6, height: 6)
                    }
                    Text(live ? "Happening now" : Format.relativeDay(event.start))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(live ? DaybookColor.now : DaybookColor.muted)
                }
                Text(event.displayTitle)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(2)
                Text(live ? "Until \(Format.time(event.end))" : Format.timeRange(event.start, event.end))
                    .font(.system(size: 11.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(DaybookColor.muted)
            }
            .padding(.vertical, 12)
            .padding(.leading, 16)
            .padding(.trailing, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(tint)
                    .frame(width: 3)
                    .padding(.vertical, 12)
                    .padding(.leading, 7)
            }
        }
    }
}
#endif
