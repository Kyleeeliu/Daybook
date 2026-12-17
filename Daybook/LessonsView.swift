import SwiftUI

struct ModulesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var width: CGFloat = 0
    @State private var query = ""
    @State private var expanded: Set<Int> = []
    @State private var seededCourse: Int?

    private var wide: Bool { width > 860 }

    private var outline: CourseOutline? {
        model.outline(for: model.moduleCourseId)
    }

    private var focus: CourseModule? {
        guard let outline else { return nil }
        return ModuleFocus.module(in: outline.modules)
    }

    private var searching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, DaybookLayout.inset(width))
                .padding(.top, wide ? 28 : 10)
                .padding(.bottom, 16)
            Rectangle()
                .fill(DaybookColor.line)
                .frame(height: 1)
            content
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: outline?.courseId) { _, id in
            seed(id)
        }
        .onAppear { seed(outline?.courseId) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow(text: "Modules", color: DaybookColor.gold)
                        Text(outline?.course ?? "Classes")
                            .font(.system(size: DaybookLayout.title(width), weight: .semibold, design: .serif))
                            .foregroundStyle(DaybookColor.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 12)
                    #if os(iOS)
                    AccountMenu()
                    #endif
                }
                Text(summary)
                    .font(.system(size: 14.5))
                    .foregroundStyle(DaybookColor.muted)
            }
            if outline != nil {
                searchField
            }
        }
    }

    private var summary: String {
        guard let outline else {
            if model.loading && model.lastUpdated == nil { return "Checking Canvas…" }
            return model.connected ? "No modules yet." : "Connect Canvas to see modules."
        }
        let modules = outline.modules.count
        let items = outline.itemCount
        let moduleText = modules == 1 ? "1 module" : "\(modules) modules"
        let itemText = items == 1 ? "1 item" : "\(items) items"
        if let focus {
            return "\(moduleText) · \(itemText) · now in \(focus.name)"
        }
        return "\(moduleText) · \(itemText)"
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DaybookColor.muted)
            TextField("Search this class", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .autocorrectionDisabled()
                .accessibilityLabel("Search this class")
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
        .frame(maxWidth: wide ? 420 : .infinity, alignment: .leading)
        .background(DaybookColor.card, in: Capsule())
        .overlay(Capsule().strokeBorder(DaybookColor.line))
    }

    @ViewBuilder
    private var content: some View {
        if model.loading && model.outlines.isEmpty && model.lastUpdated == nil {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Loading modules…")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                    SkeletonBlocks(count: 4, height: 72)
                }
                .padding(.horizontal, DaybookLayout.inset(width))
                .padding(.vertical, 22)
            }
        } else if model.outlines.isEmpty {
            EmptyState(
                icon: "square.stack.3d.up",
                title: "No modules yet",
                message: model.connected
                    ? "When a class publishes modules in Canvas, they show up here."
                    : "Connect Canvas to browse each class by module."
            ) {
                Button("Refresh") { Task { await model.refresh() } }
                    .buttonStyle(PrimaryButtonStyle(expand: false))
                    .disabled(model.loading)
            }
        } else if wide {
            HStack(alignment: .top, spacing: 0) {
                courseRail
                    .frame(width: 240)
                Rectangle()
                    .fill(DaybookColor.line)
                    .frame(width: 1)
                moduleList
            }
        } else {
            VStack(spacing: 0) {
                courseChips
                    .padding(.vertical, 12)
                Rectangle()
                    .fill(DaybookColor.line)
                    .frame(height: 1)
                moduleList
            }
        }
    }

    private var courseRail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(model.outlines) { course in
                    courseButton(course, compact: false)
                }
            }
            .padding(12)
        }
    }

    private var courseChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(model.outlines) { course in
                    courseButton(course, compact: true)
                }
            }
            .padding(.horizontal, DaybookLayout.inset(width))
        }
    }

    private func courseButton(_ course: CourseOutline, compact: Bool) -> some View {
        let selected = course.courseId == outline?.courseId
        let tint = model.tint(courseId: course.courseId)
        return Button {
            query = ""
            model.moduleCourseId = course.courseId
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(selected ? DaybookColor.paper : tint)
                    .frame(width: 8, height: 8)
                Text(course.course)
                    .font(.system(size: compact ? 13.5 : 14, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? DaybookColor.paper : DaybookColor.ink)
                    .lineLimit(1)
                if !compact {
                    Spacer(minLength: 8)
                    Text("\(course.modules.count)")
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(selected ? DaybookColor.paper.opacity(0.7) : DaybookColor.muted)
                }
            }
            .padding(.horizontal, compact ? 12 : 10)
            .padding(.vertical, compact ? 8 : 10)
            .frame(maxWidth: compact ? nil : .infinity, alignment: .leading)
            .background(selected ? DaybookColor.ink : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.98))
    }

    private var moduleList: some View {
        let rows = visibleModules
        return ScrollView {
            if rows.isEmpty {
                EmptyState(
                    icon: "magnifyingglass",
                    title: "Nothing matches",
                    message: "Try a module name or a page title from this class."
                )
                .padding(.top, 12)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(rows.enumerated()), id: \.element.module.id) { index, row in
                        moduleCard(row.module, items: row.items, open: searching || expanded.contains(row.module.id))
                            .reveal(index)
                    }
                }
                .padding(.horizontal, DaybookLayout.inset(width))
                .padding(.vertical, 22)
                .frame(maxWidth: wide ? 760 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var visibleModules: [(module: CourseModule, items: [CourseModuleItem])] {
        guard let outline else { return [] }
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty {
            return outline.modules.map { ($0, $0.items) }
        }
        return outline.modules.compactMap { module in
            if module.name.localizedStandardContains(needle) {
                return (module, module.items)
            }
            let hits = module.items.filter { $0.title.localizedStandardContains(needle) }
            return hits.isEmpty ? nil : (module, hits)
        }
    }

    private func moduleCard(_ module: CourseModule, items: [CourseModuleItem], open: Bool) -> some View {
        let current = module.id == focus?.id
        let tint = model.tint(courseId: outline?.courseId)
        let count = items.filter { $0.type != "SubHeader" }.count
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(Motion.settle) {
                    if expanded.contains(module.id) {
                        expanded.remove(module.id)
                    } else {
                        expanded.insert(module.id)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DaybookColor.muted)
                        .frame(width: 12)
                    VStack(alignment: .leading, spacing: 3) {
                        if current {
                            Eyebrow(text: "Current", color: tint)
                        }
                        Text(module.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(DaybookColor.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text(count == 1 ? "1 item" : "\(count) items")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(DaybookColor.muted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                Rectangle()
                    .fill(DaybookColor.line)
                    .frame(height: 1)
                if items.isEmpty {
                    Text("Nothing posted in this module.")
                        .font(.system(size: 14))
                        .foregroundStyle(DaybookColor.muted)
                        .padding(16)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(items) { item in
                            itemRow(item, tint: tint)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .card()
    }

    @ViewBuilder
    private func itemRow(_ item: CourseModuleItem, tint: Color) -> some View {
        if item.type == "SubHeader" {
            Text(item.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(DaybookColor.muted)
                .padding(.leading, 16 + CGFloat(item.indent) * 14)
                .padding(.trailing, 16)
                .padding(.top, 10)
                .padding(.bottom, 4)
        } else {
            Button {
                if let url = item.url { openURL(url) }
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: icon(for: item.type))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 16, height: 18)
                    Text(item.title)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(DaybookColor.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 16 + CGFloat(item.indent) * 14)
                .padding(.trailing, 16)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.99))
            .disabled(item.url == nil)
        }
    }

    private func icon(for type: String) -> String {
        switch type {
        case "Page": "doc.richtext"
        case "Assignment": "list.bullet.rectangle"
        case "Quiz": "checklist"
        case "Discussion": "bubble.left"
        case "File": "doc"
        case "ExternalUrl", "ExternalTool": "link"
        default: "circle"
        }
    }

    private func seed(_ courseId: Int?) {
        guard let courseId, seededCourse != courseId else { return }
        seededCourse = courseId
        if let focus {
            expanded = [focus.id]
        } else {
            expanded = []
        }
    }
}
