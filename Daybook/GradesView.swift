import SwiftUI
import UniformTypeIdentifiers

struct GradesView: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 0
    @State private var detail: CourseGrade?
    @State private var showScheme = false
    @AppStorage("countEstimatedGrades") private var countEstimates = true

    private var wide: Bool { width > 760 }

    private var graded: [CourseGrade] {
        model.courses.filter { $0.score != nil }
    }

    private var estimatedCount: Int {
        graded.filter(\.estimated).count
    }

    /// Classes that feed the overall average and GPA. Estimated ones only count when the toggle is on.
    private var counted: [CourseGrade] {
        countEstimates ? graded : graded.filter { !$0.estimated }
    }

    private var average: Double? { mean(counted.compactMap(\.score)) }

    /// Unweighted GPA. A mastery class adds its 0–4 score; a percentage class adds its scheme points.
    private var gpa: Double? { mean(counted.compactMap { model.gradePoints(for: $0) }) }

    private var masteryCount: Int {
        counted.filter { GradeDisplay.resolvedSource(for: $0, source: model.source(for: $0.id)) == .mastery }.count
    }

    private func mean(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if let error = model.error {
                    Banner(text: error)
                }
                if model.loading && model.courses.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Loading grades…")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(DaybookColor.muted)
                        SkeletonBlocks(count: 4, height: 140)
                    }
                } else if model.courses.isEmpty {
                    EmptyState(
                        icon: "graduationcap",
                        title: "No classes yet",
                        message: "Active Canvas courses will show up here with their current scores."
                    ) {
                        Button("Refresh") {
                            Task { await model.refresh() }
                        }
                        .buttonStyle(PrimaryButtonStyle(expand: false))
                        .disabled(model.loading)
                    }
                } else {
                    overview
                        .reveal(0)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: wide ? 270 : 300), spacing: 16)], spacing: 16) {
                        ForEach(Array(model.courses.enumerated()), id: \.element.id) { index, course in
                            CourseCard(course: course, tint: model.tint(courseId: course.id), counts: countEstimates) {
                                detail = course
                            }
                            .reveal(index + 2)
                        }
                    }
                }
            }
            .padding(.horizontal, DaybookLayout.inset(width))
            .padding(.top, wide ? 30 : 10)
            .padding(.bottom, 56)
            .frame(maxWidth: 1060, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(DaybookColor.paper.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .refreshable { await model.refresh() }
        .sheet(item: $detail) { course in
            GradeDetailView(course: course, tint: model.tint(courseId: course.id))
        }
        .sheet(isPresented: $showScheme) {
            SchemeEditor()
        }
    }

    private var header: some View {
        ScreenHeader(
            eyebrow: "Current term",
            title: "Grades",
            titleSize: DaybookLayout.title(width),
            subtitle: subtitle
        )
    }

    private var subtitle: String {
        if model.courses.isEmpty { return "Live from Canvas" }
        let posted = graded.count - estimatedCount
        var line = "\(model.courses.count) classes · \(posted) with posted scores"
        if estimatedCount > 0 { line += " · \(estimatedCount) estimated ★" }
        return line
    }

    private var overviewLine: String {
        guard !counted.isEmpty else {
            return "Scores will appear as teachers post them."
        }
        let name = model.gradeScheme.isStandard ? "the standard scale" : "your grading scheme"
        let mastery = masteryCount
        let percentage = counted.count - mastery
        if mastery == 0 {
            return "Unweighted across \(counted.count) classes, using \(name). Set a class to mastery to use its 0–4 score."
        }
        if percentage == 0 {
            return "Unweighted across \(counted.count) classes, each from a mastery score."
        }
        let masteryLabel = mastery == 1 ? "1 on mastery" : "\(mastery) on mastery"
        let percentageLabel = percentage == 1 ? "1 on a percentage" : "\(percentage) on a percentage"
        return "Unweighted across \(counted.count) classes, using \(name) · \(masteryLabel), \(percentageLabel)."
    }

    private var percentLine: String? {
        average.map { "\(Format.number(($0 * 10).rounded() / 10))% average" }
    }

    private var estimateToggle: some View {
        Toggle(isOn: Binding(
            get: { countEstimates },
            set: { value in withAnimation(Motion.spring) { countEstimates = value } }
        )) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(DaybookColor.gold)
                Text("Count estimated grades")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(DaybookColor.ink)
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(DaybookColor.moss)
        .fixedSize()
        .padding(.top, 6)
    }

    private var headlineText: String {
        guard let gpa else { return "—" }
        return Format.gpa(gpa)
    }

    private var ringValue: Double? {
        gpa.map { $0 / 4 * 100 }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: wide ? 36 : 20) {
                ZStack {
                    GradeRing(value: ringValue, size: wide ? 136 : 106, lineWidth: wide ? 12 : 10, tint: DaybookColor.moss)
                    VStack(spacing: 1) {
                        Text(headlineText)
                            .font(.system(size: wide ? 28 : 22, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(DaybookColor.ink)
                            .contentTransition(.numericText())
                        Text("GPA")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(1.1)
                            .foregroundStyle(DaybookColor.muted)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "Overall GPA")
                    Text(gpa.map { Format.gpa($0) } ?? "—")
                        .font(.system(size: wide ? 46 : 36, weight: .semibold, design: .serif))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.ink)
                        .contentTransition(.numericText())
                    Text(overviewLine)
                        .font(.system(size: 14))
                        .foregroundStyle(DaybookColor.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    if let percentLine {
                        Text(percentLine)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(DaybookColor.faint)
                    }
                    if estimatedCount > 0 {
                        estimateToggle
                    }
                }
                if wide {
                    Spacer(minLength: 24)
                    bars
                        .frame(maxWidth: 340)
                }
            }
            HStack(spacing: 12) {
                Button(model.gradeScheme.isStandard ? "Grading scheme" : "Custom scheme") {
                    showScheme = true
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DaybookColor.moss)
            }
        }
        .padding(wide ? 30 : 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(
                colors: [DaybookColor.moss.opacity(0.11), DaybookColor.card.opacity(0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .card(radius: 24)
    }

    private var bars: some View {
        let sorted = counted.sorted { (model.shownGrade($0).value ?? -1) > (model.shownGrade($1).value ?? -1) }
        return VStack(alignment: .leading, spacing: 11) {
            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, course in
                let shown = model.shownGrade(course)
                HStack(spacing: 10) {
                    Text(course.estimated ? "\(course.name) ★" : course.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                        .frame(width: 128, alignment: .leading)
                    AnimatedBar(fraction: barFraction(shown), tint: model.tint(courseId: course.id), delay: 0.2 + Double(index) * 0.07)
                    Text(GradeDisplay.text(shown))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.muted)
                        .frame(width: 42, alignment: .trailing)
                }
            }
        }
    }

    private func barFraction(_ shown: GradeDisplay.Shown) -> Double {
        guard let ring = shown.ring else { return 0.04 }
        return min(max(ring / 100, 0.04), 1)
    }
}

private struct CourseCard: View {
    @Environment(AppModel.self) private var model
    let course: CourseGrade
    let tint: Color
    let counts: Bool
    let onOpen: () -> Void
    @State private var hovering = false

    private var shown: GradeDisplay.Shown { model.shownGrade(course) }

    private var letter: String {
        (course.letter(using: model.gradeScheme) ?? "—").replacingOccurrences(of: "-", with: "−")
    }

    private var countedAs: ClassSource {
        GradeDisplay.choice(stored: model.source(for: course.id), course: course)
    }

    private var sideText: String {
        let resolved = GradeDisplay.resolvedSource(for: course, source: model.source(for: course.id))
        if resolved == .mastery {
            return course.score.map { "\(Format.number($0))%" } ?? "No percent"
        }
        if let mastery = course.mastery {
            return "Mastery \(Format.gpa(mastery))"
        }
        return course.score.map { "\(Format.number($0))%" } ?? "No percent"
    }

    private var sideDimmed: Bool {
        (course.score == nil && course.mastery == nil) || (course.estimated && !counts)
    }

    private var subtitle: String {
        [course.teacher, course.code.isEmpty ? nil : course.code]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 18) {
                    classHeader
                    scoreRow
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(course.name), grade breakdown")
            sourcePicker
        }
        .padding(18)
        .background {
            ZStack(alignment: .topTrailing) {
                Color.clear
                Circle()
                    .fill(tint.opacity(hovering ? 0.2 : 0.12))
                    .frame(width: 170, height: 170)
                    .blur(radius: 46)
                    .offset(x: 60, y: -70)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .card(radius: 20, lifted: hovering)
        .offset(y: hovering ? -3 : 0)
        .onHover { inside in
            withAnimation(Motion.hover) { hovering = inside }
        }
    }

    private var classHeader: some View {
        HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(course.name)
                        .font(.system(size: 16.5, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(2, reservesSpace: true)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(DaybookColor.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 5) {
                    HStack(spacing: 4) {
                        Text(letter)
                        if course.estimated {
                            Image(systemName: "star.fill")
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(course.score == nil ? DaybookColor.faint : tint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background((course.score == nil ? DaybookColor.faint : tint).opacity(0.13), in: Capsule())
                    .help("This class's scale: \(course.scaleSummary)")
                    Text(sideText)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(sideDimmed ? DaybookColor.faint : DaybookColor.muted)
                        .contentTransition(.numericText())
                }
            }
    }

    private var scoreRow: some View {
        HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(GradeDisplay.text(shown))
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(shown.value == nil ? DaybookColor.faint : DaybookColor.ink)
                            .contentTransition(.numericText())
                        if shown.suffix == "%" {
                            Text("%")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(DaybookColor.muted)
                        }
                    }
                    Text(shown.caption)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(DaybookColor.faint)
                    Text("Breakdown")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tint)
                    if course.estimated {
                        Text(counts ? "★ Counts toward your GPA" : "★ Not counted in your GPA")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(counts ? DaybookColor.gold : DaybookColor.faint)
                            .contentTransition(.opacity)
                            .padding(.top, 2)
                    }
                }
                Spacer()
                GradeRing(value: shown.ring, size: 50, lineWidth: 5.5, tint: tint)
            }
    }

    private var sourcePicker: some View {
        PillPicker(
            options: [
                PillOption(value: ClassSource.percentage, label: "Percentage"),
                PillOption(value: ClassSource.mastery, label: "Mastery"),
            ],
            selection: Binding(
                get: { countedAs },
                set: { model.setSource($0, for: course.id) }
            ),
            compact: true
        )
    }
}

private struct GradeDetailView: View {
    @Environment(AppModel.self) private var model
    let course: CourseGrade
    let tint: Color
    @Environment(\.dismiss) private var dismiss

    private var shown: GradeDisplay.Shown { model.shownGrade(course) }

    private var letter: String {
        (course.letter(using: model.gradeScheme) ?? "—").replacingOccurrences(of: "-", with: "−")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                scoreBlock
                sourcePicker
                note
                if let breakdown = course.breakdown, !breakdown.groups.isEmpty {
                    groupsSection(breakdown)
                }
                scaleBlock
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DaybookColor.paper)
        .presentationBackground(DaybookColor.paper)
        #if os(iOS)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        #else
        .frame(width: 480)
        .frame(minHeight: 420)
        #endif
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: course.code.isEmpty ? "Class" : course.code)
                Text(course.name)
                    .font(.system(size: 28, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let teacher = course.teacher {
                    Text(teacher)
                        .font(.system(size: 13))
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            Spacer(minLength: 8)
            CircleIconButton(systemName: "xmark") { dismiss() }
                .accessibilityLabel("Close")
        }
    }

    private var scoreBlock: some View {
        HStack(alignment: .center, spacing: 16) {
            GradeRing(value: shown.ring, size: 72, lineWidth: 7, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(GradeDisplay.text(shown))
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(shown.value == nil ? DaybookColor.faint : DaybookColor.ink)
                    if shown.suffix == "%" {
                        Text("%")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(DaybookColor.muted)
                    }
                }
                HStack(spacing: 8) {
                    Text(letter)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(course.score == nil ? DaybookColor.faint : tint)
                    if let score = course.score {
                        Text("\(Format.number(score))%")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(DaybookColor.muted)
                    }
                    if let mastery = course.mastery {
                        Text("Mastery \(Format.gpa(mastery))")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(DaybookColor.muted)
                    }
                }
                Text(shown.caption)
                    .font(.system(size: 12))
                    .foregroundStyle(DaybookColor.muted)
            }
            Spacer(minLength: 0)
        }
    }

    private var sourcePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Count this class as")
            PillPicker(
                options: [
                    PillOption(value: ClassSource.percentage, label: "Percentage"),
                    PillOption(value: ClassSource.mastery, label: "Mastery"),
                ],
                selection: Binding(
                    get: { GradeDisplay.choice(stored: model.source(for: course.id), course: course) },
                    set: { model.setSource($0, for: course.id) }
                )
            )
            Text(sourceNote)
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sourceNote: String {
        switch GradeDisplay.choice(stored: model.source(for: course.id), course: course) {
        case .mastery:
            if let mastery = course.mastery {
                return "This \(Format.gpa(mastery)) of 4 is what this class adds to your GPA. Other classes can still use a percentage."
            }
            return "Canvas has no outcome scores for this class, so its percentage still goes into the GPA."
        case .percentage, .automatic:
            return "The percent becomes a letter, and that letter's points go into the GPA. A mastery class adds its 0–4 score instead."
        }
    }

    @ViewBuilder
    private var note: some View {
        switch explanation {
        case .text(let message):
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        case .banner(let message):
            Banner(text: message, tone: DaybookColor.gold, icon: "scale.3d")
        }
    }

    private var explanation: DetailNote {
        if course.scoreKind == .mastery, let mastery = course.mastery {
            return .text("Canvas hasn't posted a percent for this class. The GPA is the average of the outcome scores, \(Format.gpa(mastery)) of 4.")
        }
        if course.estimated {
            if course.breakdown?.appliesWeights == true {
                return .text("Canvas hasn't posted a total. This estimate weights each assignment group, applies drop rules, and leaves out ungraded work.")
            }
            return .text("Canvas hasn't posted a total. This estimate adds up graded points. Drop rules still apply, and ungraded work is left out.")
        }
        if let posted = course.score, let calculated = course.breakdown?.percent {
            if Format.number(posted) == Format.number(calculated) {
                return .text("Matches the score Canvas posted.")
            }
            return .banner("Canvas posted \(Format.number(posted))%. These groups add up to \(Format.number(calculated))%.")
        }
        if course.score != nil && course.breakdown == nil {
            return .text("This is the score Canvas posted. Assignment groups couldn't be loaded.")
        }
        if course.score != nil {
            return .text("This is the score Canvas posted.")
        }
        if course.breakdown?.groups.contains(where: { $0.possible > 0 || $0.earned > 0 }) == true {
            return .text("These groups have graded work, but it doesn't add up to a course total yet.")
        }
        return .text("No grade posted yet, and there's no graded work to estimate from.")
    }

    private func groupsSection(_ breakdown: GradeBreakdown) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Assignment groups")
            Text(breakdown.appliesWeights
                ? "A group with nothing graded yet is left out, and the rest are scaled to 100%."
                : "This class totals points, so group weights are not applied.")
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(breakdown.groups.enumerated()), id: \.element.id) { index, group in
                groupRow(group, weighted: breakdown.appliesWeights)
                    .reveal(index)
            }
        }
    }

    private func groupRow(_ group: GradeGroupScore, weighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(group.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DaybookColor.ink)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if weighted {
                    Text("\(Format.number(group.weight))%")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(pointsLine(group))
                    .font(.system(size: 12.5))
                    .foregroundStyle(DaybookColor.muted)
                Spacer(minLength: 8)
                Text(group.percent.map { "\(Format.number($0))%" } ?? "—")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(group.percent == nil ? DaybookColor.faint : DaybookColor.ink)
            }
            if let percent = group.percent {
                AnimatedBar(fraction: min(max(percent / 100, 0), 1), tint: tint)
            }
            if group.dropped > 0 {
                Text(group.dropped == 1 ? "1 score dropped" : "\(group.dropped) scores dropped")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(DaybookColor.gold)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: 16)
    }

    private func pointsLine(_ group: GradeGroupScore) -> String {
        if group.possible > 0 {
            return "\(Format.number(group.earned)) of \(Format.number(group.possible)) pts"
        }
        if group.earned > 0 {
            return "\(Format.number(group.earned)) extra-credit pts"
        }
        return "Nothing graded yet"
    }

    private var scaleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: "Grade scale")
            Text(course.scale.isEmpty
                ? "Canvas didn't send a scale for this class, so letters follow your grading scheme."
                : "Letters follow this class's own Canvas scale. GPA points follow your grading scheme.")
                .font(.system(size: 13))
                .foregroundStyle(DaybookColor.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text(course.scaleSummary)
                .font(.system(size: 12.5))
                .foregroundStyle(DaybookColor.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private enum DetailNote {
    case text(String)
    case banner(String)
}

private struct BandDraft: Identifiable {
    var id = UUID()
    var letter: String
    var minimum: String
    var points: String

    init(_ band: SchemeBand) {
        letter = band.letter
        minimum = Format.number(band.minPercent)
        points = Format.gpa(band.points)
    }

    init() {
        letter = ""
        minimum = ""
        points = ""
    }
}

private struct SchemeEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [BandDraft] = []
    @State private var importing = false
    @State private var pasting = false
    @State private var paste = ""
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Eyebrow(text: "Grades")
                        Text("Grading scheme")
                            .font(.system(size: 28, weight: .semibold, design: .serif))
                            .foregroundStyle(DaybookColor.ink)
                    }
                    Spacer(minLength: 8)
                    CircleIconButton(systemName: "xmark") { dismiss() }
                        .accessibilityLabel("Close")
                }
                Text("Each letter needs the lowest percent that earns it, and the GPA points it is worth. A class's own Canvas scale still picks the letter when Canvas sends one. These cutoffs are used when it doesn't.")
                    .font(.system(size: 14))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
                headerRow
                ForEach($rows) { $row in
                    HStack(spacing: 8) {
                        field($row.letter, width: 64)
                        field($row.minimum, width: 72)
                        field($row.points, width: 72)
                        Spacer(minLength: 0)
                        if rows.count > 2 {
                            Button {
                                rows.removeAll { $0.id == row.id }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(DaybookColor.faint)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(row.letter)")
                        }
                    }
                }
                HStack(spacing: 14) {
                    Button("Add a row") { rows.append(BandDraft()) }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.moss)
                    Button("Import a file") { importing = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.moss)
                    Button(pasting ? "Hide paste" : "Paste a table") {
                        withAnimation(Motion.spring) { pasting.toggle() }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DaybookColor.moss)
                }
                if pasting {
                    TextEditor(text: $paste)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(minHeight: 120)
                        .padding(8)
                        .card(radius: 12)
                    Button("Use this table") { apply(paste) }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DaybookColor.ink)
                }
                Text("A row looks like A, 94, 4.0 or A- 3.7. A header row is ignored.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(DaybookColor.faint)
                    .fixedSize(horizontal: false, vertical: true)
                if let message {
                    Banner(text: message, tone: DaybookColor.gold, icon: "tablecells")
                }
                HStack(spacing: 12) {
                    Button("Reset") {
                        rows = GradeScheme.standard.sorted.map { BandDraft($0) }
                        message = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DaybookColor.muted)
                    Spacer()
                    Button("Save scheme") { save() }
                        .buttonStyle(PrimaryButtonStyle(expand: false))
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(DaybookColor.paper)
        .presentationBackground(DaybookColor.paper)
        #if os(iOS)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        #else
        .frame(width: 460)
        .frame(minHeight: 520)
        #endif
        .onAppear {
            if rows.isEmpty {
                rows = model.gradeScheme.sorted.map { BandDraft($0) }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .json, .text]) { result in
            switch result {
            case .success(let url):
                let opened = url.startAccessingSecurityScopedResource()
                defer { if opened { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    apply(text)
                } else {
                    message = "That file could not be read as text."
                }
            case .failure:
                message = "The file could not be opened."
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            Text("Letter").frame(width: 64, alignment: .leading)
            Text("From %").frame(width: 72, alignment: .leading)
            Text("Points").frame(width: 72, alignment: .leading)
            Spacer(minLength: 0)
        }
        .font(.system(size: 11, weight: .bold))
        .foregroundStyle(DaybookColor.faint)
    }

    private func field(_ text: Binding<String>, width: CGFloat) -> some View {
        TextField("", text: text)
            .textFieldStyle(.plain)
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(width: width)
            .background(DaybookColor.raised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(DaybookColor.line))
    }

    private func apply(_ text: String) {
        guard let scheme = GradeScheme.parse(text) else {
            message = "Use rows like A, 94, 4.0. At least two letters are needed."
            return
        }
        rows = scheme.sorted.map { BandDraft($0) }
        message = "Imported \(rows.count) letters. Save to use them."
    }

    private func save() {
        let bands = rows.compactMap { row -> SchemeBand? in
            let letter = GradeScheme.normalize(row.letter)
            guard letter.contains(where: \.isLetter),
                  let minimum = Double(row.minimum.filter { $0.isNumber || $0 == "." }),
                  let points = Double(row.points.filter { $0.isNumber || $0 == "." || $0 == "-" })
            else { return nil }
            return SchemeBand(letter: letter, minPercent: minimum, points: points)
        }
        guard let scheme = GradeScheme(bands: bands).bands.count >= 2 ? GradeScheme(bands: bands) : nil else {
            message = "Keep at least two rows, each with a letter, a percent, and points."
            return
        }
        model.gradeScheme = scheme
        dismiss()
    }
}
