import SwiftUI

struct GradesView: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 0
    @State private var detail: CourseGrade?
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

    private var average: Double? {
        let scores = counted.compactMap(\.score)
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / Double(scores.count)
    }

    /// Unweighted GPA: each counted class weighs the same, on the standard 4.0 scale.
    private var gpa: Double? {
        let points = counted.compactMap(\.gradePoints)
        guard !points.isEmpty else { return nil }
        return points.reduce(0, +) / Double(points.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if let error = model.error {
                    Banner(text: error)
                }
                if model.loading && model.courses.isEmpty {
                    SkeletonBlocks(count: 4, height: 140)
                } else if model.courses.isEmpty {
                    EmptyState(icon: "graduationcap", title: "No classes yet", message: "Active Canvas courses will show up here with their current scores.")
                } else {
                    overview
                        .reveal(0)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: wide ? 270 : 300), spacing: 16)], spacing: 16) {
                        ForEach(Array(model.courses.enumerated()), id: \.element.id) { index, course in
                            Button {
                                detail = course
                            } label: {
                                CourseCard(course: course, tint: model.tint(courseId: course.id), counts: countEstimates)
                            }
                            .buttonStyle(.plain)
                            .focusEffectDisabled()
                            .accessibilityLabel("\(course.name), grade breakdown")
                            .reveal(index + 2)
                        }
                    }
                }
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
        .sheet(item: $detail) { course in
            GradeDetailView(course: course, tint: model.tint(courseId: course.id))
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: "Current term")
                Text("Grades")
                    .font(.system(size: wide ? 40 : 32, weight: .semibold, design: .serif))
                    .foregroundStyle(DaybookColor.ink)
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(DaybookColor.muted)
            }
            Spacer(minLength: 12)
            #if os(iOS)
            AccountMenu()
            #endif
        }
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
        var line = "Unweighted across \(counted.count) graded classes."
        if let mastery = counted.first(where: { $0.mastery != nil }) {
            line += " \(mastery.name) is graded on mastery."
        }
        return line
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

    private var overview: some View {
        HStack(alignment: .center, spacing: wide ? 36 : 20) {
            ZStack {
                GradeRing(value: average, size: wide ? 136 : 106, lineWidth: wide ? 12 : 10, tint: DaybookColor.moss)
                VStack(spacing: 1) {
                    Text(average.map { Format.number(($0 * 10).rounded() / 10) } ?? "—")
                        .font(.system(size: wide ? 34 : 27, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.ink)
                        .contentTransition(.numericText())
                    Text("AVERAGE")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "Overall GPA")
                Text(gpa.map { Format.gpa($0) } ?? "No grades yet")
                    .font(.system(size: wide ? 46 : 36, weight: .semibold, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(DaybookColor.ink)
                    .contentTransition(.numericText())
                Text(overviewLine)
                    .font(.system(size: 14))
                    .foregroundStyle(DaybookColor.muted)
                    .fixedSize(horizontal: false, vertical: true)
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
        let sorted = counted.sorted { ($0.score ?? 0) > ($1.score ?? 0) }
        return VStack(alignment: .leading, spacing: 11) {
            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, course in
                HStack(spacing: 10) {
                    Text(course.estimated ? "\(course.name) ★" : course.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DaybookColor.ink)
                        .lineLimit(1)
                        .frame(width: 128, alignment: .leading)
                    AnimatedBar(fraction: barFraction(course.score), tint: model.tint(courseId: course.id), delay: 0.2 + Double(index) * 0.07)
                    Text(Format.number(course.score ?? 0))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(DaybookColor.muted)
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
    }

    private func barFraction(_ score: Double?) -> Double {
        min(max(((score ?? 0) - 60) / 40, 0.04), 1)
    }
}

private struct CourseCard: View {
    let course: CourseGrade
    let tint: Color
    let counts: Bool
    @State private var hovering = false

    private var letter: String {
        (course.letter ?? "—").replacingOccurrences(of: "-", with: "−")
    }

    private var gpaText: String {
        course.gradePoints.map { "GPA \(Format.gpa($0))" } ?? "No GPA yet"
    }

    private var gpaDimmed: Bool {
        course.gradePoints == nil || (course.estimated && !counts)
    }

    private var caption: String {
        if let mastery = course.mastery { return "Mastery \(Format.gpa(mastery)) of 4" }
        if course.estimated {
            if course.breakdown?.appliesWeights == true { return "Estimated · weighted" }
            if let earned = course.pointsEarned, let possible = course.pointsPossible {
                return "Estimated · \(Format.number(earned)) of \(Format.number(possible)) pts"
            }
            return "Estimated"
        }
        return course.score == nil ? "No grade posted yet" : "Current score"
    }

    private var subtitle: String {
        [course.teacher, course.code.isEmpty ? nil : course.code]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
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
                    Text(gpaText)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(gpaDimmed ? DaybookColor.faint : DaybookColor.muted)
                        .contentTransition(.numericText())
                }
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(course.score.map { Format.number($0) } ?? "—")
                            .font(.system(size: 36, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(course.score == nil ? DaybookColor.faint : DaybookColor.ink)
                            .contentTransition(.numericText())
                        if course.score != nil {
                            Text("%")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(DaybookColor.muted)
                        }
                    }
                    Text(caption)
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
                GradeRing(value: course.score, size: 50, lineWidth: 5.5, tint: tint)
            }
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
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { hovering = inside }
        }
    }
}

private struct GradeDetailView: View {
    let course: CourseGrade
    let tint: Color
    @Environment(\.dismiss) private var dismiss

    private var letter: String {
        (course.letter ?? "—").replacingOccurrences(of: "-", with: "−")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                scoreBlock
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
            GradeRing(value: course.score, size: 72, lineWidth: 7, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(course.score.map { Format.number($0) } ?? "—")
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(course.score == nil ? DaybookColor.faint : DaybookColor.ink)
                    if course.score != nil {
                        Text("%")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(DaybookColor.muted)
                    }
                }
                HStack(spacing: 8) {
                    Text(letter)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(course.score == nil ? DaybookColor.faint : tint)
                    Text(course.gradePoints.map { "GPA \(Format.gpa($0))" } ?? "No GPA yet")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(DaybookColor.muted)
                }
            }
            Spacer(minLength: 0)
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
        if let mastery = course.mastery {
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
                ? "Canvas didn't send a scale for this class, so letters follow Canvas's default."
                : "Letters follow this class's own scale.")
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
