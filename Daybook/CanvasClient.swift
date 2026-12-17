import Foundation

struct CourseGrade: Identifiable, Hashable {
    let id: Int
    let name: String
    let teacher: String?
    let code: String
    /// Percent. For mastery-graded classes this is the outcome average converted from the 0–4 scale.
    let score: Double?
    let grade: String?
    /// Average of learning outcomes on the 0–4 mastery scale, when the class is graded that way.
    let mastery: Double?
    /// True when Canvas posts no grade and `score` comes from assignment groups.
    let estimated: Bool
    /// Where `score` came from. `mastery` is kept even when a percent is also posted, so a class can be read either way.
    let scoreKind: ScoreKind
    let pointsEarned: Double?
    let pointsPossible: Double?
    /// This class's own letter-grade boundaries from Canvas, highest first. Empty if Canvas could not be asked.
    let scale: [GradeBand]
    /// Group-by-group total. Nil for a mastery class, or when the groups could not be loaded.
    let breakdown: GradeBreakdown?
}

struct GradeBand: Hashable {
    let letter: String
    let minPercent: Double

    /// Canvas's built-in scale, used only when a class's own scale cannot be read.
    static let canvasDefault: [GradeBand] = [
        GradeBand(letter: "A", minPercent: 94),
        GradeBand(letter: "A-", minPercent: 90),
        GradeBand(letter: "B+", minPercent: 87),
        GradeBand(letter: "B", minPercent: 84),
        GradeBand(letter: "B-", minPercent: 80),
        GradeBand(letter: "C+", minPercent: 77),
        GradeBand(letter: "C", minPercent: 74),
        GradeBand(letter: "C-", minPercent: 70),
        GradeBand(letter: "D+", minPercent: 67),
        GradeBand(letter: "D", minPercent: 64),
        GradeBand(letter: "D-", minPercent: 61),
        GradeBand(letter: "F", minPercent: 0),
    ]
}

extension CourseGrade {
    private var bands: [GradeBand] {
        (scale.isEmpty ? GradeBand.canvasDefault : scale).sorted { $0.minPercent > $1.minPercent }
    }

    /// Letter for this class. A posted Canvas letter wins. Otherwise the class's own scale is used,
    /// then the grading scheme's cutoffs when Canvas sent no scale.
    func letter(using scheme: GradeScheme) -> String? {
        if let grade, !grade.isEmpty { return grade }
        guard let score else { return nil }
        let canvas = scale.sorted { $0.minPercent > $1.minPercent }
        let rows = canvas.isEmpty ? scheme.asGradeBands : canvas
        let rounded = (score * 100).rounded() / 100
        return (rows.first { rounded >= $0.minPercent } ?? rows.last)?.letter
    }

    var letter: String? { letter(using: .standard) }

    /// GPA on the standard scheme, with mastery used only when that is how Canvas graded the class.
    var gradePoints: Double? {
        GradeDisplay.points(for: self, source: .automatic, scheme: .standard)
    }

    /// For example "A 94%+ · A− 90%+ · B+ 87%+ …"
    var scaleSummary: String {
        bands.map { "\($0.letter.replacingOccurrences(of: "-", with: "−")) \(Format.number($0.minPercent))%+" }
            .joined(separator: " · ")
    }
}

struct HomeworkItem: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let courseId: Int?
    let course: String
    let due: Date?
    let points: Double?
    let missing: Bool
    let url: URL?
    /// Canvas planner type, such as "assignment". Needed to mark the item complete.
    let plannableType: String
    let plannableId: Int?
    var overrideId: Int?
    var done: Bool

    /// Same assignment can arrive from the planner and from missing submissions.
    var key: String { "\(courseId ?? 0)-\(plannableId.map(String.init) ?? id)" }

    var statusLabel: String {
        if done { return "Complete" }
        if missing { return "Missing" }
        return "To do"
    }
}

enum HomeworkList {
    enum Filter: Hashable, CaseIterable {
        case all, today, week, missing, done

        var title: String {
            switch self {
            case .all: "All"
            case .today: "Today"
            case .week: "This week"
            case .missing: "Missing"
            case .done: "Done"
            }
        }
    }

    /// One rule for the list, the tiles, and search. Done items only appear in Done.
    static func includes(_ item: HomeworkItem, filter: Filter, courseId: Int?, query: String, now: Date) -> Bool {
        if let courseId, item.courseId != courseId { return false }
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !needle.isEmpty {
            let haystack = "\(item.title) \(item.course)"
            if !haystack.localizedStandardContains(needle) { return false }
        }
        switch filter {
        case .done:
            return item.done
        case .all:
            return !item.done
        case .missing:
            return !item.done && item.missing
        case .today:
            guard !item.done, let due = item.due else { return false }
            return Calendar.current.isDate(due, inSameDayAs: now)
        case .week:
            guard !item.done, let due = item.due else { return false }
            let start = Calendar.current.startOfDay(for: now)
            let end = Calendar.current.date(byAdding: .day, value: 7, to: start) ?? start
            return due >= start && due < end
        }
    }
}

struct CanvasSnapshot {
    let userName: String?
    let courses: [CourseGrade]
    let homework: [HomeworkItem]
    let lessons: [ClassLesson]
    let outlines: [CourseOutline]
}

enum CanvasError: LocalizedError {
    case unauthorized
    case message(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            "Canvas rejected the token. Make a new one in Canvas settings."
        case .message(let text):
            text
        }
    }
}

/// The school's Canvas address (for example `yourschool.instructure.com`). Not secret, so it lives in UserDefaults.
enum CanvasHost {
    static let defaultsKey = "canvasHost"

    static var saved: String? {
        UserDefaults.standard.string(forKey: defaultsKey)
    }

    static func save(_ host: String) {
        UserDefaults.standard.set(host, forKey: defaultsKey)
    }

    /// Accepts "school.instructure.com", "https://school.instructure.com/courses/1", etc. Returns the bare host.
    static func normalize(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return nil }
        if !text.contains("://") { text = "https://" + text }
        guard let host = URL(string: text)?.host, host.contains("."), !host.contains(" ") else { return nil }
        return host
    }
}

struct CanvasClient {
    let token: String
    let host: String
    private var base: URL { URL(string: "https://\(host)/api/v1")! }

    func load() async throws -> CanvasSnapshot {
        async let courses = fetchCourses()
        async let planner = fetchPlanner()
        async let missing = fetchMissing()
        async let user = fetchUserName()
        let (bundle, plannerRows, missingRows) = try await (courses, planner, missing)
        return CanvasSnapshot(
            userName: await user,
            courses: bundle.courses,
            homework: merge(planner: plannerRows, missing: missingRows, courses: bundle.courses),
            lessons: bundle.lessons,
            outlines: bundle.outlines
        )
    }

    private func fetchUserName() async -> String? {
        guard let user: UserDTO = try? await getObject("users/self") else { return nil }
        return user.shortName ?? user.name
    }

    private func fetchCourses() async throws -> CourseBundle {
        let rows: [CourseDTO] = try await get(
            "courses",
            query: [
                URLQueryItem(name: "enrollment_state", value: "active"),
                URLQueryItem(name: "include[]", value: "total_scores"),
                URLQueryItem(name: "include[]", value: "sections"),
                URLQueryItem(name: "per_page", value: "50"),
            ]
        )
        var seen = Set<Int>()
        let unique = rows.filter { seen.insert($0.id).inserted }
        let ids = unique.map(\.id)
        let names = Dictionary(uniqueKeysWithValues: unique.map { ($0.id, Self.clean($0.name).name) })
        async let courseWorkTask = fetchCourseWork(for: unique, names: names)
        async let masteryTask = fetchMastery(courseIds: ids)
        async let scalesTask = fetchScales(courseIds: ids)
        let mastery = await masteryTask
        let scales = await scalesTask
        let grouped = unique.filter { !GradeChoice.usesMastery(posted: postedScore($0), masteryAverage: mastery[$0.id]) }
        let breakdowns = await fetchBreakdowns(for: grouped)
        let mapped: [CourseGrade] = unique.map { dto in
            let enrollment = dto.enrollments?.first { isStudent($0.type) && $0.computedCurrentScore?.value != nil }
                ?? dto.enrollments?.first { isStudent($0.type) }
            let cleaned = Self.clean(dto.name)
            let posted = enrollment?.computedCurrentScore?.value
            let choice = GradeChoice.resolve(
                posted: posted,
                masteryAverage: mastery[dto.id],
                breakdown: breakdowns[dto.id]
            )
            let outcome = mastery[dto.id]
            let kind: ScoreKind = if posted != nil {
                ScoreKind.posted
            } else if outcome != nil {
                ScoreKind.mastery
            } else if choice.estimated {
                ScoreKind.estimated
            } else {
                ScoreKind.none
            }
            return CourseGrade(
                id: dto.id,
                name: cleaned.name,
                teacher: cleaned.teacher,
                code: dto.courseCode ?? "",
                score: choice.score,
                grade: kind == .mastery ? nil : enrollment?.computedCurrentGrade,
                mastery: outcome,
                estimated: choice.estimated,
                scoreKind: kind,
                pointsEarned: choice.estimated ? choice.breakdown?.earned : nil,
                pointsPossible: choice.estimated ? choice.breakdown?.possible : nil,
                scale: scales[dto.id] ?? [],
                breakdown: choice.breakdown
            )
        }
        let grades = mapped.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let work = await courseWorkTask
        return CourseBundle(courses: grades, lessons: work.lessons, outlines: work.outlines)
    }

    func pagePlainText(courseId: Int, pageURL: String) async -> String? {
        struct PageBody: Decodable { let body: String? }
        guard let page: PageBody = try? await getObject("courses/\(courseId)/pages/\(pageURL)"),
              let body = page.body
        else { return nil }
        let text = LessonText.plain(body)
        guard !text.isEmpty else { return nil }
        return String(text.prefix(4000))
    }

    private func fetchCourseWork(for courses: [CourseDTO], names: [Int: String]) async -> CourseWork {
        await withTaskGroup(of: CourseWork.self) { group in
            for course in courses {
                group.addTask {
                    guard let modules = try? await self.modules(courseId: course.id) else {
                        return CourseWork(lessons: [], outlines: [])
                    }
                    let courseName = names[course.id] ?? Self.clean(course.name).name
                    let sorted = modules.sorted { ($0.position ?? .max) < ($1.position ?? .max) }
                    var outlineModules: [CourseModule] = []
                    var inputs: [ModuleItemInput] = []
                    for module in sorted {
                        let rows = (module.items ?? []).sorted { ($0.position ?? .max) < ($1.position ?? .max) }
                        var visible: [CourseModuleItem] = []
                        for item in rows {
                            if item.published == false { continue }
                            let title = item.title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                            if title.isEmpty { continue }
                            visible.append(
                                CourseModuleItem(
                                    id: item.id,
                                    title: title,
                                    type: item.type,
                                    indent: max(0, item.indent ?? 0),
                                    url: self.absolute(item.htmlUrl)
                                )
                            )
                            inputs.append(
                                ModuleItemInput(
                                    id: item.id,
                                    moduleName: module.name,
                                    title: item.title,
                                    type: item.type,
                                    pageURL: item.pageUrl,
                                    htmlURL: item.htmlUrl,
                                    due: parseDate(item.contentDetails?.dueAt)
                                )
                            )
                        }
                        let name = module.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                        outlineModules.append(CourseModule(id: module.id, name: name.isEmpty ? "Module" : name, items: visible))
                    }
                    let lessons = LessonPlan.lessons(
                        courseId: course.id,
                        course: courseName,
                        section: self.sectionName(for: course),
                        items: inputs
                    )
                    let outline = CourseOutline(courseId: course.id, course: courseName, modules: outlineModules)
                    return CourseWork(lessons: lessons, outlines: [outline])
                }
            }
            var lessons: [ClassLesson] = []
            var outlines: [CourseOutline] = []
            for await work in group {
                lessons.append(contentsOf: work.lessons)
                outlines.append(contentsOf: work.outlines)
            }
            outlines.sort { $0.course.localizedCaseInsensitiveCompare($1.course) == .orderedAscending }
            return CourseWork(lessons: lessons, outlines: outlines)
        }
    }

    private func modules(courseId: Int) async throws -> [ModuleDTO] {
        try await get(
            "courses/\(courseId)/modules",
            query: [
                URLQueryItem(name: "include[]", value: "items"),
                URLQueryItem(name: "include[]", value: "content_details"),
                URLQueryItem(name: "per_page", value: "50"),
            ]
        )
    }

    private func sectionName(for course: CourseDTO) -> String? {
        let enrollment = course.enrollments?.first { isStudent($0.type) && $0.courseSectionId != nil }
            ?? course.enrollments?.first { isStudent($0.type) }
        guard let id = enrollment?.courseSectionId else { return nil }
        return course.sections.first { $0.id == id }?.name
    }

    /// Each class's own letter-grade boundaries (custom scheme if the teacher set one, else Canvas's default).
    private func fetchScales(courseIds: [Int]) async -> [Int: [GradeBand]] {
        await withTaskGroup(of: (Int, [GradeBand]?).self) { group in
            for id in courseIds {
                group.addTask { (id, try? await self.gradingScale(courseId: id)) }
            }
            var result: [Int: [GradeBand]] = [:]
            for await (id, value) in group {
                if let value, !value.isEmpty { result[id] = value }
            }
            return result
        }
    }

    private func gradingScale(courseId: Int) async throws -> [GradeBand]? {
        let course: SchemeCourseDTO = try await getObject(
            "courses/\(courseId)",
            query: [URLQueryItem(name: "include[]", value: "grading_scheme")]
        )
        return course.gradingScheme?.map {
            GradeBand(letter: $0.name, minPercent: ($0.value * 100 * 100).rounded() / 100)
        }
    }

    private func postedScore(_ dto: CourseDTO) -> Double? {
        dto.enrollments?.first { isStudent($0.type) && $0.computedCurrentScore?.value != nil }?
            .computedCurrentScore?.value
    }

    /// Assignment groups for every class that is not graded solely from outcome averages.
    private func fetchBreakdowns(for courses: [CourseDTO]) async -> [Int: GradeBreakdown] {
        await withTaskGroup(of: (Int, GradeBreakdown)?.self) { group in
            for course in courses {
                group.addTask {
                    guard let value = try? await self.breakdown(for: course) else { return nil }
                    return (course.id, value)
                }
            }
            var result: [Int: GradeBreakdown] = [:]
            for await pair in group {
                if let pair { result[pair.0] = pair.1 }
            }
            return result
        }
    }

    private func breakdown(for course: CourseDTO) async throws -> GradeBreakdown {
        let rows: [AssignmentGroupDTO] = try await get(
            "courses/\(course.id)/assignment_groups",
            query: [
                URLQueryItem(name: "include[]", value: "assignments"),
                URLQueryItem(name: "include[]", value: "submission"),
                URLQueryItem(name: "per_page", value: "50"),
            ]
        )
        let groups = rows.sorted {
            let left = $0.position ?? Int.max
            let right = $1.position ?? Int.max
            return left == right ? $0.id < $1.id : left < right
        }.map { row in
            GradeGroup(
                id: row.id,
                name: row.name,
                weight: row.groupWeight,
                dropLowest: row.rules?.dropLowest ?? 0,
                dropHighest: row.rules?.dropHighest ?? 0,
                neverDrop: Set(row.rules?.neverDrop ?? []),
                assignments: row.assignments.compactMap(Self.gradeWork)
            )
        }
        return GradeMath.score(GradeCourse(applyWeights: course.applyAssignmentGroupWeights ?? false, groups: groups))
    }

    /// Graded, visible work. Ungraded submissions stay in the list with a nil score so the calculator can ignore them.
    private static func gradeWork(_ row: GroupAssignmentDTO) -> GradeWork? {
        if row.gradingType == "not_graded" || row.published == false { return nil }
        let submission = row.submission
        let score = submission?.score?.value
        let graded = submission?.workflowState == "graded" && score != nil
        return GradeWork(
            id: row.id,
            pointsPossible: row.pointsPossible?.value ?? 0,
            score: graded ? score : nil,
            excluded: submission?.excused == true || row.omitFromFinalGrade == true
        )
    }

    static let masteryMax = 4.0

    /// Outcome averages for every course. A class is treated as mastery only when Canvas has not
    /// posted a current score; a traditional class that also has outcomes keeps its posted grade.
    private func fetchMastery(courseIds: [Int]) async -> [Int: Double] {
        await withTaskGroup(of: (Int, Double?).self) { group in
            for id in courseIds {
                group.addTask { (id, try? await self.masteryAverage(courseId: id)) }
            }
            var result: [Int: Double] = [:]
            for await (id, value) in group {
                if let value { result[id] = value }
            }
            return result
        }
    }

    private func masteryAverage(courseId: Int) async throws -> Double? {
        let (data, _) = try await send(
            endpoint("courses/\(courseId)/outcome_rollups", query: [URLQueryItem(name: "user_ids[]", value: "self")])
        )
        let body = try JSONDecoder().decode(RollupsDTO.self, from: data)
        guard let first = body.rollups.first else { return nil }
        let values = first.scores.compactMap { $0.score?.value }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private func fetchPlanner() async throws -> [PlannerDTO] {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 14, to: start) ?? start
        return try await get(
            "planner/items",
            query: [
                URLQueryItem(name: "start_date", value: iso(start)),
                URLQueryItem(name: "end_date", value: iso(end)),
                URLQueryItem(name: "filter", value: "incomplete_items"),
                URLQueryItem(name: "per_page", value: "50"),
            ]
        )
    }

    private func fetchMissing() async throws -> [AssignmentDTO] {
        try await get("users/self/missing_submissions", query: [URLQueryItem(name: "per_page", value: "50")])
    }

    private func merge(planner: [PlannerDTO], missing: [AssignmentDTO], courses: [CourseGrade]) -> [HomeworkItem] {
        let names = Dictionary(uniqueKeysWithValues: courses.map { ($0.id, $0.name) })
        var items: [HomeworkItem] = []
        var seen = Set<String>()

        for row in missing {
            let key = "\(row.courseId ?? 0)-\(row.id)"
            guard seen.insert(key).inserted else { continue }
            items.append(
                HomeworkItem(
                    id: "missing-\(key)",
                    title: row.name,
                    courseId: row.courseId,
                    course: names[row.courseId ?? -1] ?? "Class",
                    due: parseDate(row.dueAt),
                    points: row.pointsPossible?.value,
                    missing: true,
                    url: absolute(row.htmlUrl),
                    plannableType: "assignment",
                    plannableId: row.id,
                    overrideId: nil,
                    done: false
                )
            )
        }

        for row in planner {
            if row.plannableType == "announcement" || row.plannableType == "calendar_event" { continue }
            guard let title = row.plannable?.title ?? row.plannable?.name else { continue }
            let key = "\(row.courseId ?? 0)-\(row.plannableId ?? title.hashValue)"
            if seen.contains(key) { continue }
            if row.submissions?.submitted == true { continue }
            seen.insert(key)
            let due = parseDate(row.plannable?.dueAt) ?? parseDate(row.plannableDate)
            items.append(
                HomeworkItem(
                    id: "plan-\(key)",
                    title: title,
                    courseId: row.courseId,
                    course: names[row.courseId ?? -1] ?? row.contextName.map { Self.clean($0).name } ?? "Class",
                    due: due,
                    points: row.plannable?.pointsPossible?.value,
                    missing: row.submissions?.missing == true,
                    url: absolute(row.htmlUrl),
                    plannableType: row.plannableType ?? "assignment",
                    plannableId: row.plannableId,
                    overrideId: row.plannerOverride?.id,
                    done: row.plannerOverride?.markedComplete == true
                )
            )
        }

        return items.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
    }

    static func clean(_ raw: String) -> (name: String, teacher: String?) {
        let base = raw.components(separatedBy: "  ").first ?? raw
        let terms: Set<String> = ["fall", "spring", "winter", "summer"]
        var kept: [String] = []
        var teacher: String?
        for word in base.split(separator: " ").map(String.init) {
            let letters = word.filter(\.isLetter)
            let roman = !letters.isEmpty && letters.allSatisfy { "IVXLC".contains($0) }
            if letters.count >= 3, letters == letters.uppercased(), !roman {
                teacher = word.capitalized
                continue
            }
            if terms.contains(word.lowercased()) { continue }
            kept.append(word)
        }
        let name = kept.joined(separator: " ")
        return (name.isEmpty ? base : name, teacher)
    }

    private func endpoint(_ path: String, query: [URLQueryItem] = []) -> URL {
        var url = base
        for part in path.split(separator: "/") {
            url.append(path: String(part))
        }
        if !query.isEmpty { url.append(queryItems: query) }
        return url
    }

    /// Marks a planner item done, or reopens it. Creates the Canvas override the first time.
    func setComplete(_ item: HomeworkItem, done: Bool) async throws -> Int {
        guard let plannableId = item.plannableId else {
            throw CanvasError.message("Canvas didn't include an id for this assignment.")
        }
        if let overrideId = item.overrideId {
            return try await updateOverride(overrideId, done: done)
        }
        do {
            return try await createOverride(type: item.plannableType, id: plannableId, done: done)
        } catch {
            if let existing = try? await findOverride(type: item.plannableType, id: plannableId) {
                return try await updateOverride(existing, done: done)
            }
            throw error
        }
    }

    private func createOverride(type: String, id: Int, done: Bool) async throws -> Int {
        let created: PlannerOverrideDTO = try await write(
            "POST",
            "planner/overrides",
            json: ["plannable_type": type, "plannable_id": id, "marked_complete": done]
        )
        return created.id
    }

    private func updateOverride(_ id: Int, done: Bool) async throws -> Int {
        let updated: PlannerOverrideDTO = try await write(
            "PUT",
            "planner/overrides/\(id)",
            json: ["marked_complete": done]
        )
        return updated.id
    }

    private func findOverride(type: String, id: Int) async throws -> Int? {
        let rows: [PlannerOverrideDTO] = try await get("planner/overrides", query: [URLQueryItem(name: "per_page", value: "50")])
        return rows.first { $0.plannableType == type && $0.plannableId == id }?.id
    }

    private func write<T: Decodable>(_ method: String, _ path: String, json: [String: Any]) async throws -> T {
        var request = URLRequest(url: endpoint(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: json)
        let (data, _) = try await send(request)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CanvasError.message("Canvas didn't confirm that update.")
        }
    }

    private func send(_ url: URL) async throws -> (Data, HTTPURLResponse?) {
        try await send(URLRequest(url: url))
    }

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse?) {
        var request = request
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 0
        if status == 401 { throw CanvasError.unauthorized }
        guard (200..<300).contains(status) else {
            throw CanvasError.message("Canvas returned status \(status).")
        }
        return (data, http)
    }

    private func getObject<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let (data, _) = try await send(endpoint(path, query: query))
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem]) async throws -> [T] {
        var page = endpoint(path, query: query)
        var all: [T] = []
        for _ in 0..<6 {
            let (data, response) = try await send(page)
            all.append(contentsOf: try JSONDecoder().decode([T].self, from: data))
            guard let next = nextLink(response?.value(forHTTPHeaderField: "Link")) else { break }
            page = next
        }
        return all
    }

    private func nextLink(_ header: String?) -> URL? {
        guard let header else { return nil }
        for part in header.split(separator: ",") {
            let piece = part.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            guard piece.count >= 2, piece[1].contains("rel=\"next\"") else { continue }
            let raw = piece[0].trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
            guard let url = URL(string: raw), url.host == host else { return nil }
            return url
        }
        return nil
    }

    private func absolute(_ path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        if let url = URL(string: path), url.scheme != nil { return url }
        return URL(string: "https://\(host)")?.appending(path: path)
    }

    private func isStudent(_ type: String?) -> Bool {
        (type ?? "").localizedCaseInsensitiveContains("student")
    }
}

private struct UserDTO: Decodable {
    let name: String?
    let shortName: String?

    enum CodingKeys: String, CodingKey {
        case name
        case shortName = "short_name"
    }
}

private struct CourseWork {
    var lessons: [ClassLesson]
    var outlines: [CourseOutline]
}

private struct CourseBundle {
    var courses: [CourseGrade]
    var lessons: [ClassLesson]
    var outlines: [CourseOutline]
}

private struct CourseDTO: Decodable {
    let id: Int
    let name: String
    let courseCode: String?
    let enrollments: [EnrollmentDTO]?
    let applyAssignmentGroupWeights: Bool?
    let sections: [CourseSectionDTO]

    enum CodingKeys: String, CodingKey {
        case id, name, enrollments, sections
        case courseCode = "course_code"
        case applyAssignmentGroupWeights = "apply_assignment_group_weights"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        courseCode = try container.decodeIfPresent(String.self, forKey: .courseCode)
        enrollments = try container.decodeIfPresent([EnrollmentDTO].self, forKey: .enrollments)
        applyAssignmentGroupWeights = try container.decodeIfPresent(Bool.self, forKey: .applyAssignmentGroupWeights)
        sections = (try? container.decodeIfPresent([CourseSectionDTO].self, forKey: .sections)) ?? []
    }
}

private struct CourseSectionDTO: Decodable {
    let id: Int
    let name: String
}

private struct EnrollmentDTO: Decodable {
    let type: String?
    let courseSectionId: Int?
    let computedCurrentScore: FlexNumber?
    let computedCurrentGrade: String?

    enum CodingKeys: String, CodingKey {
        case type
        case courseSectionId = "course_section_id"
        case computedCurrentScore = "computed_current_score"
        case computedCurrentGrade = "computed_current_grade"
    }
}

private struct ModuleDTO: Decodable {
    let id: Int
    let name: String
    let position: Int?
    let items: [ModuleItemDTO]?
}

private struct ModuleItemDTO: Decodable {
    let id: Int
    let title: String
    let type: String
    let position: Int?
    let indent: Int?
    let published: Bool?
    let htmlUrl: String?
    let pageUrl: String?
    let contentDetails: ModuleContentDTO?

    enum CodingKeys: String, CodingKey {
        case id, title, type, position, indent, published
        case htmlUrl = "html_url"
        case pageUrl = "page_url"
        case contentDetails = "content_details"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? ""
        type = (try? container.decodeIfPresent(String.self, forKey: .type)) ?? ""
        position = try? container.decodeIfPresent(Int.self, forKey: .position)
        indent = try? container.decodeIfPresent(Int.self, forKey: .indent)
        published = try? container.decodeIfPresent(Bool.self, forKey: .published)
        htmlUrl = try? container.decodeIfPresent(String.self, forKey: .htmlUrl)
        pageUrl = try? container.decodeIfPresent(String.self, forKey: .pageUrl)
        contentDetails = try? container.decodeIfPresent(ModuleContentDTO.self, forKey: .contentDetails)
    }
}

private struct ModuleContentDTO: Decodable {
    let dueAt: String?

    enum CodingKeys: String, CodingKey {
        case dueAt = "due_at"
    }
}

private struct SchemeCourseDTO: Decodable {
    let gradingScheme: [SchemeEntryDTO]?

    enum CodingKeys: String, CodingKey {
        case gradingScheme = "grading_scheme"
    }
}

/// Canvas sends each boundary as a two-item array: `["A", 0.94]`.
private struct SchemeEntryDTO: Decodable {
    let name: String
    let value: Double

    init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        name = try container.decode(String.self)
        value = try container.decode(Double.self)
    }
}

private struct AssignmentGroupDTO: Decodable {
    let id: Int
    let name: String
    let position: Int?
    let groupWeight: Double
    let rules: GroupRulesDTO?
    let assignments: [GroupAssignmentDTO]

    enum CodingKeys: String, CodingKey {
        case id, name, position, rules, assignments
        case groupWeight = "group_weight"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Group"
        position = try? container.decodeIfPresent(Int.self, forKey: .position)
        groupWeight = (try? container.decodeIfPresent(FlexNumber.self, forKey: .groupWeight)).flatMap { $0?.value } ?? 0
        rules = try? container.decodeIfPresent(GroupRulesDTO.self, forKey: .rules)
        assignments = (try? container.decodeIfPresent([GroupAssignmentDTO].self, forKey: .assignments)) ?? []
    }
}

private struct GroupRulesDTO: Decodable {
    let dropLowest: Int
    let dropHighest: Int
    let neverDrop: [Int]

    enum CodingKeys: String, CodingKey {
        case dropLowest = "drop_lowest"
        case dropHighest = "drop_highest"
        case neverDrop = "never_drop"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dropLowest = Self.int(container, .dropLowest)
        dropHighest = Self.int(container, .dropHighest)
        if let ids = try? container.decodeIfPresent([Int].self, forKey: .neverDrop) {
            neverDrop = ids
        } else if let numbers = try? container.decodeIfPresent([FlexNumber].self, forKey: .neverDrop) {
            neverDrop = numbers.compactMap { $0.value.map { Int($0) } }
        } else {
            neverDrop = []
        }
    }

    private static func int(_ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> Int {
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) { return value }
        if let value = (try? container.decodeIfPresent(FlexNumber.self, forKey: key)).flatMap({ $0?.value }) { return Int(value) }
        return 0
    }
}

private struct GroupAssignmentDTO: Decodable {
    let id: Int
    let pointsPossible: FlexNumber?
    let omitFromFinalGrade: Bool?
    let gradingType: String?
    let published: Bool?
    let submission: GradedSubmissionDTO?

    enum CodingKeys: String, CodingKey {
        case id, published, submission
        case pointsPossible = "points_possible"
        case omitFromFinalGrade = "omit_from_final_grade"
        case gradingType = "grading_type"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        pointsPossible = try? container.decodeIfPresent(FlexNumber.self, forKey: .pointsPossible)
        omitFromFinalGrade = try? container.decodeIfPresent(Bool.self, forKey: .omitFromFinalGrade)
        gradingType = try? container.decodeIfPresent(String.self, forKey: .gradingType)
        published = try? container.decodeIfPresent(Bool.self, forKey: .published)
        submission = try? container.decodeIfPresent(GradedSubmissionDTO.self, forKey: .submission)
    }
}

private struct GradedSubmissionDTO: Decodable {
    let score: FlexNumber?
    let workflowState: String?
    let excused: Bool?

    enum CodingKeys: String, CodingKey {
        case score, excused
        case workflowState = "workflow_state"
    }
}

private struct RollupsDTO: Decodable {
    let rollups: [RollupDTO]
}

private struct RollupDTO: Decodable {
    let scores: [OutcomeScoreDTO]
}

private struct OutcomeScoreDTO: Decodable {
    let score: FlexNumber?
}

private struct PlannerDTO: Decodable {
    let courseId: Int?
    let contextName: String?
    let plannableId: Int?
    let plannableType: String?
    let plannableDate: String?
    let htmlUrl: String?
    let plannable: PlannableDTO?
    let submissions: SubmissionDTO?
    let plannerOverride: PlannerOverrideDTO?

    enum CodingKeys: String, CodingKey {
        case plannable, submissions
        case courseId = "course_id"
        case contextName = "context_name"
        case plannableId = "plannable_id"
        case plannableType = "plannable_type"
        case plannableDate = "plannable_date"
        case htmlUrl = "html_url"
        case plannerOverride = "planner_override"
    }
}

private struct PlannerOverrideDTO: Decodable {
    let id: Int
    let plannableType: String?
    let plannableId: Int?
    let markedComplete: Bool?

    enum CodingKeys: String, CodingKey {
        case id
        case plannableType = "plannable_type"
        case plannableId = "plannable_id"
        case markedComplete = "marked_complete"
    }
}

private struct PlannableDTO: Decodable {
    let title: String?
    let name: String?
    let dueAt: String?
    let pointsPossible: FlexNumber?

    enum CodingKeys: String, CodingKey {
        case title, name
        case dueAt = "due_at"
        case pointsPossible = "points_possible"
    }
}

private struct SubmissionDTO: Decodable {
    let submitted: Bool?
    let missing: Bool?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self) {
            submitted = try? container.decodeIfPresent(Bool.self, forKey: .submitted)
            missing = try? container.decodeIfPresent(Bool.self, forKey: .missing)
        } else {
            submitted = nil
            missing = nil
        }
    }

    enum CodingKeys: String, CodingKey {
        case submitted, missing
    }
}

private struct AssignmentDTO: Decodable {
    let id: Int
    let courseId: Int?
    let name: String
    let dueAt: String?
    let pointsPossible: FlexNumber?
    let htmlUrl: String?

    enum CodingKeys: String, CodingKey {
        case id, name
        case courseId = "course_id"
        case dueAt = "due_at"
        case pointsPossible = "points_possible"
        case htmlUrl = "html_url"
    }
}

private struct FlexNumber: Decodable {
    let value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = nil
        } else if let number = try? container.decode(Double.self) {
            value = number
        } else if let number = try? container.decode(Int.self) {
            value = Double(number)
        } else if let text = try? container.decode(String.self) {
            value = Double(text)
        } else {
            value = nil
        }
    }
}

func parseDate(_ string: String?) -> Date? {
    guard let string, !string.isEmpty else { return nil }
    let withFraction = ISO8601DateFormatter()
    withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = withFraction.date(from: string) { return date }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: string)
}

private func iso(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.string(from: date)
}
