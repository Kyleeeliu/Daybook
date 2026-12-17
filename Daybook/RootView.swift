import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case dashboard, homework, grades, lessons, schedule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Dashboard"
        case .homework: "Homework"
        case .grades: "Grades"
        case .lessons: "Modules"
        case .schedule: "Schedule"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .homework: "list.bullet"
        case .grades: "chart.bar"
        case .lessons: "square.stack.3d.up"
        case .schedule: "calendar"
        }
    }

    var tint: Color {
        switch self {
        case .dashboard: DaybookColor.clay
        case .homework: DaybookColor.clay
        case .grades: DaybookColor.moss
        case .lessons: DaybookColor.gold
        case .schedule: DaybookColor.slate
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .dashboard: "0"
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
            if model.gate == .app {
                AppShell()
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
            } else {
                AccountView()
                    .transition(.opacity)
            }
        }
        .animation(Motion.settle, value: model.gate)
        .task { model.bootstrap() }
    }
}

struct PageView: View {
    let page: Page

    var body: some View {
        switch page {
        case .dashboard: DashboardView()
        case .homework: HomeworkView()
        case .grades: GradesView()
        case .lessons: ModulesView()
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
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.page) {
            ForEach(Page.allCases) { item in
                PageView(page: item)
                    .tag(item)
                    .tabItem { Label(item.title, systemImage: item.icon) }
            }
        }
    }
}
#endif

#if os(macOS)
private struct MacShell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            header
            PageView(page: model.page)
                .id(model.page)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            BottomBar(page: $model.page)
        }
        .background(DaybookColor.paper)
        .animation(Motion.allowed(reduceMotion), value: model.page)
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Daybook")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text(Format.shortDay(Date()))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DaybookColor.muted)
            }
            Spacer(minLength: 8)
            Button {
                Task { await model.refresh() }
            } label: {
                ZStack {
                    if model.loading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                    }
                }
                .frame(width: 32, height: 32)
                .foregroundStyle(DaybookColor.muted)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.9))
            .help("Refresh (⌘R)")
            .disabled(model.loading)
            AccountMenu()
        }
        .padding(.leading, 78)
        .padding(.trailing, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }
}

private struct BottomBar: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    @Namespace private var selection
    @State private var hovered: Page?
    @State private var width: CGFloat = 900

    private var compact: Bool { width < 760 }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
            HStack(spacing: compact ? 2 : 6) {
                ForEach(Page.allCases) { item in
                    tab(item)
                }
            }
            .padding(.horizontal, compact ? 8 : 18)
            .padding(.vertical, 8)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func tab(_ item: Page) -> some View {
        let selected = page == item
        return Button {
            withAnimation(Motion.settle) { page = item }
        } label: {
            VStack(spacing: compact ? 0 : 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: item.icon)
                        .font(.system(size: compact ? 15 : 16, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? item.tint : DaybookColor.muted)
                        .frame(height: 18)
                    if let badge = badge(for: item) {
                        Text(badge.text)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(badge.alert ? DaybookColor.onTint : DaybookColor.ink)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(
                                Capsule().fill(badge.alert ? DaybookColor.clay : DaybookColor.ink.opacity(0.08))
                            )
                            .offset(x: 10, y: -6)
                            .contentTransition(.numericText())
                    }
                }
                if !compact {
                    Text(item.title)
                        .font(.system(size: 11, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? DaybookColor.ink : DaybookColor.muted)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 8 : 7)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(DaybookColor.card)
                        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(DaybookColor.line)
                        )
                        .matchedGeometryEffect(id: "tab", in: selection)
                } else if hovered == item {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(DaybookColor.ink.opacity(0.045))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(item.title) (⌘\(item.shortcut.character))")
        .onHover { inside in
            withAnimation(Motion.hover) {
                hovered = inside ? item : (hovered == item ? nil : hovered)
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func badge(for item: Page) -> (text: String, alert: Bool)? {
        switch item {
        case .dashboard, .grades:
            return nil
        case .homework:
            let count = model.openHomeworkCount
            return count == 0 ? nil : ("\(count)", model.missingCount > 0)
        case .lessons:
            return nil
        case .schedule:
            let now = Date()
            let left = model.events(on: now).timed.filter { $0.end > now }.count
            return left == 0 ? nil : ("\(left)", false)
        }
    }
}
#endif
