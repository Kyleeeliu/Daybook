import EventKit
import Foundation
import SwiftUI

enum AccountGate: Equatable {
    case restoring
    case create
    case confirmEmail
    case signIn
    case canvas
    case calendar
    case app
}

@MainActor
@Observable
final class AppModel {
    var gate: AccountGate = .restoring
    var page: Page = .dashboard
    var accountEmail: String?
    var tokenDraft = ""
    var hostDraft = CanvasHost.saved ?? ""
    var connected = false
    var userName: String?
    var courses: [CourseGrade] = []
    var homework: [HomeworkItem] = HomeworkArchive.load() {
        didSet { HomeworkArchive.save(homework) }
    }
    var pendingComplete: Set<String> = []
    var lessons: [ClassLesson] = []
    var lessonNotes: [String: String] = [:]
    var outlines: [CourseOutline] = []
    var moduleCourseId: Int?
    var events: [ScheduleEvent] = []
    var loading = false
    var googleLoading = false
    var error: String?
    var lastUpdated: Date?
    var calendarAccess: CalendarAccess = .unknown
    var gradeScheme = GradeSettings.scheme {
        didSet { GradeSettings.scheme = gradeScheme }
    }
    var classSources = GradeSettings.sources {
        didSet { GradeSettings.sources = classSources }
    }

    private var courseOrder: [Int: Int] = [:]
    private let store = EKEventStore()
    private var token = ""
    private var host = ""
    private var session: AccountSession?
    private let googleAuth = GoogleAuth()
    private var accountName: String?
    private var bootstrapped = false

    private static let calendarAskedKey = "calendarStepDone"

    init() {
        if AccountClient.storedSession() == nil {
            gate = .create
        }
    }

    var firstName: String? {
        userName?.split(separator: " ").first.map(String.init)
    }

    var missingCount: Int {
        homework.filter { $0.missing && !$0.done }.count
    }

    var openHomeworkCount: Int {
        homework.filter { !$0.done }.count
    }

    /// What the sidebar and the Homework page say about the last Canvas refresh.
    func syncDescription(now: Date) -> String {
        if loading { return "Syncing with Canvas…" }
        if error != nil {
            if let lastUpdated {
                return "Couldn't refresh · homework is from \(Format.ago(lastUpdated, now: now))"
            }
            return "Couldn't refresh"
        }
        guard let lastUpdated else { return "Not synced yet" }
        let when = Format.ago(lastUpdated, now: now)
        if now.timeIntervalSince(lastUpdated) >= 2 * 60 * 60 {
            return "Synced \(when) · may be out of date"
        }
        return "Synced \(when)"
    }

    var nextEvent: ScheduleEvent? {
        let now = Date()
        return events.first { !$0.isAllDay && $0.end > now }
    }

    func bootstrap() {
        guard !bootstrapped else { return }
        bootstrapped = true
        guard let saved = AccountClient.storedSession() else {
            gate = .create
            return
        }
        session = saved
        accountEmail = saved.email
        Task { await restore(saved) }
    }

    func showCreate() {
        error = nil
        gate = .create
    }

    func showSignIn() {
        error = nil
        gate = .signIn
    }

    func createAccount(name: String, email: String, password: String) async {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !name.isEmpty else {
            error = "Enter your name."
            return
        }
        guard name.count <= 80 else {
            error = "Use a shorter name."
            return
        }
        guard Self.isEmail(email) else {
            error = "Enter the email you want for this account."
            return
        }
        guard password.count >= 8 else {
            error = "Use a password of at least 8 characters."
            return
        }
        loading = true
        error = nil
        do {
            let result = try await AccountClient.signUp(email: email, password: password, name: name)
            accountName = name
            accountEmail = email
            if let created = result.session {
                let saved = try await AccountClient.saveProfile(session: created, name: name)
                session = saved
                AccountClient.store(saved)
                prefillCanvasDraft()
                loading = false
                gate = .canvas
            } else {
                loading = false
                gate = .confirmEmail
            }
        } catch {
            loading = false
            self.error = error.localizedDescription
        }
    }

    func signIn(email: String, password: String, name: String?) async {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Self.isEmail(email) else {
            error = "Enter the email for your account."
            return
        }
        guard !password.isEmpty else {
            error = "Enter your password."
            return
        }
        loading = true
        error = nil
        do {
            var current = try await AccountClient.signIn(email: email, password: password)
            AccountClient.store(current)
            session = current
            accountEmail = email
            if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
                accountName = name
                current = try await AccountClient.saveProfile(session: current, name: name)
                session = current
                AccountClient.store(current)
            }
            try await openSavedCanvas(current)
        } catch {
            loading = false
            self.error = error.localizedDescription
        }
    }

    func signInWithGoogle() async {
        googleLoading = true
        error = nil
        defer { googleLoading = false }
        do {
            var current = try await googleAuth.signIn()
            AccountClient.store(current)
            session = current
            accountEmail = current.email
            if let name = await AccountClient.displayName(session: current) {
                accountName = name
                current = try await AccountClient.saveProfile(session: current, name: name)
                session = current
                AccountClient.store(current)
            }
            try await openSavedCanvas(current)
        } catch is GoogleAuthCanceled {
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func submitCanvas() async {
        guard let current = session else {
            error = "Sign in again to continue."
            gate = .signIn
            return
        }
        guard let chosenHost = CanvasHost.normalize(hostDraft) else {
            error = "Enter your school's Canvas address, like yourschool.instructure.com."
            return
        }
        let trimmed = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = "Paste the Canvas token first."
            return
        }
        loading = true
        error = nil
        do {
            let result = try await CanvasClient(token: trimmed, host: chosenHost).load()
            let saved = try await AccountClient.saveProfile(
                session: current,
                name: accountName,
                canvasHost: chosenHost,
                canvasToken: trimmed
            )
            session = saved
            AccountClient.store(saved)
            Keychain.saveToken(trimmed)
            CanvasHost.save(chosenHost)
            token = trimmed
            host = chosenHost
            hostDraft = chosenHost
            tokenDraft = ""
            apply(result)
            loading = false
            connected = true
            await loadCalendar()
            advanceAfterCanvas()
        } catch {
            loading = false
            self.error = error.localizedDescription
        }
    }

    func allowCalendarDuringSetup() async {
        error = nil
        await allowCalendar()
        if calendarAccess == .denied {
            error = "Calendar access is off. Turn it on in \(DaybookCopy.calendarPrivacy), or continue without it."
            return
        }
        finishSetup()
    }

    func continueWithoutCalendar() {
        error = nil
        finishSetup()
    }

    func signOut() {
        let existing = session
        session = nil
        accountEmail = nil
        accountName = nil
        Keychain.deleteSession()
        Keychain.deleteToken()
        UserDefaults.standard.removeObject(forKey: Self.calendarAskedKey)
        token = ""
        host = ""
        tokenDraft = ""
        connected = false
        userName = nil
        courses = []
        homework = []
        lessons = []
        lessonNotes = [:]
        outlines = []
        moduleCourseId = nil
        events = []
        pendingComplete = []
        lastUpdated = nil
        error = nil
        loading = false
        gate = .create
        if let existing {
            Task { await AccountClient.signOut(existing) }
        }
    }

    private func restore(_ saved: AccountSession) async {
        do {
            let loaded = try await AccountClient.profile(session: saved)
            session = loaded.session
            AccountClient.store(loaded.session)
            accountEmail = loaded.session.email
            accountName = loaded.profile?.displayName
            if accountName == nil {
                accountName = await AccountClient.displayName(session: loaded.session)
            }
            if let host = loaded.profile?.canvasHost, let canvasToken = loaded.profile?.canvasToken {
                do {
                    try await useCanvas(token: canvasToken, host: host)
                    loading = false
                    advanceAfterCanvas()
                } catch {
                    hostDraft = host
                    tokenDraft = ""
                    loading = false
                    self.error = "Couldn't reach Canvas with the saved token. Paste a new one."
                    gate = .canvas
                }
                return
            }
            prefillCanvasDraft()
            loading = false
            gate = .canvas
        } catch {
            Keychain.deleteSession()
            session = nil
            loading = false
            self.error = "Sign in again to continue."
            gate = .signIn
        }
    }

    private func openSavedCanvas(_ current: AccountSession) async throws {
        let loaded = try await AccountClient.profile(session: current)
        session = loaded.session
        AccountClient.store(loaded.session)
        if accountName == nil {
            accountName = loaded.profile?.displayName
        }
        if accountName == nil {
            accountName = await AccountClient.displayName(session: loaded.session)
        }
        if let host = loaded.profile?.canvasHost, let canvasToken = loaded.profile?.canvasToken {
            do {
                try await useCanvas(token: canvasToken, host: host)
                loading = false
                advanceAfterCanvas()
            } catch {
                hostDraft = host
                tokenDraft = ""
                loading = false
                self.error = "Couldn't reach Canvas with the saved token. Paste a new one."
                gate = .canvas
            }
            return
        }
        prefillCanvasDraft()
        loading = false
        gate = .canvas
    }

    private func useCanvas(token canvasToken: String, host chosenHost: String) async throws {
        let result = try await CanvasClient(token: canvasToken, host: chosenHost).load()
        Keychain.saveToken(canvasToken)
        CanvasHost.save(chosenHost)
        token = canvasToken
        host = chosenHost
        hostDraft = chosenHost
        tokenDraft = ""
        apply(result)
        connected = true
        await loadCalendar()
    }

    private func prefillCanvasDraft() {
        if hostDraft.isEmpty { hostDraft = CanvasHost.saved ?? "" }
        if tokenDraft.isEmpty, let local = Keychain.loadToken() {
            tokenDraft = local
        }
    }

    private func advanceAfterCanvas() {
        if calendarAccess == .unknown && !UserDefaults.standard.bool(forKey: Self.calendarAskedKey) {
            gate = .calendar
        } else {
            gate = .app
        }
    }

    private func finishSetup() {
        UserDefaults.standard.set(true, forKey: Self.calendarAskedKey)
        gate = .app
    }

    private static func isEmail(_ email: String) -> Bool {
        email.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) != nil
    }

    func refresh() async {
        guard !token.isEmpty, !loading else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            let result = try await CanvasClient(token: token, host: host).load()
            withAnimation(Motion.settle) {
                apply(result)
            }
        } catch {
            self.error = error.localizedDescription
        }
        await loadCalendar()
    }

    private func apply(_ result: CanvasSnapshot) {
        courses = result.courses
        courseOrder = Dictionary(uniqueKeysWithValues: result.courses.enumerated().map { ($1.id, $0) })
        let doneKeys = Set(homework.filter(\.done).map(\.key))
        let open = result.homework.filter { !$0.done && !doneKeys.contains($0.key) }
        var done = homework.filter(\.done)
        for item in result.homework where item.done && !done.contains(where: { $0.key == item.key }) {
            done.append(item)
        }
        homework = open + done
        lessons = result.lessons
        lessonNotes = [:]
        outlines = result.outlines
        if let moduleCourseId, !result.outlines.contains(where: { $0.courseId == moduleCourseId }) {
            self.moduleCourseId = result.outlines.first?.courseId
        } else if moduleCourseId == nil {
            moduleCourseId = result.outlines.first?.courseId
        }
        userName = result.userName ?? accountName
        lastUpdated = Date()
    }

    func setDone(_ item: HomeworkItem, _ done: Bool) async {
        guard item.plannableId != nil else {
            error = "Canvas didn't include an id for this assignment, so it can't be marked from Daybook."
            return
        }
        guard !pendingComplete.contains(item.id) else { return }
        pendingComplete = pendingComplete.union([item.id])
        defer { pendingComplete = pendingComplete.subtracting([item.id]) }
        do {
            let overrideId = try await CanvasClient(token: token, host: host).setComplete(item, done: done)
            guard let index = homework.firstIndex(where: { $0.key == item.key }) else { return }
            withAnimation(Motion.settle) {
                homework[index].done = done
                homework[index].overrideId = overrideId
            }
            error = nil
        } catch {
            self.error = "Couldn't update that assignment. \(error.localizedDescription)"
        }
    }

    func allowCalendar() async {
        let granted = await SchoolCalendar.requestAccess(store)
        withAnimation(Motion.settle) {
            calendarAccess = granted ? .allowed : .denied
        }
        if granted { loadEvents() }
    }

    func loadCalendar() async {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            calendarAccess = .allowed
            loadEvents()
        case .denied, .restricted, .writeOnly:
            calendarAccess = .denied
        default:
            calendarAccess = .unknown
        }
    }

    private func loadEvents() {
        events = SchoolCalendar.events(store: store, past: 14, days: 22)
    }

    func source(for courseId: Int) -> ClassSource {
        classSources[courseId] ?? .automatic
    }

    func setSource(_ source: ClassSource, for courseId: Int) {
        if source == .automatic {
            classSources[courseId] = nil
        } else {
            classSources[courseId] = source
        }
    }

    func shownGrade(_ course: CourseGrade) -> GradeDisplay.Shown {
        GradeDisplay.shown(course: course, source: source(for: course.id), scheme: gradeScheme)
    }

    func gradePoints(for course: CourseGrade) -> Double? {
        GradeDisplay.points(for: course, source: source(for: course.id), scheme: gradeScheme)
    }

    func tint(courseId: Int?) -> Color {
        guard let courseId, let index = courseOrder[courseId] else { return DaybookColor.muted }
        return CoursePalette.color(at: index)
    }

    func course(for event: ScheduleEvent) -> CourseGrade? {
        let hit = CourseMatch.match(
            title: event.displayTitle,
            courses: courses.map { CourseMatch.Course(id: $0.id, name: $0.name, code: $0.code) }
        )
        guard let hit else { return nil }
        return courses.first { $0.id == hit.id }
    }

    func tint(for event: ScheduleEvent) -> Color {
        course(for: event).map { tint(courseId: $0.id) } ?? event.color
    }

    func events(on day: Date) -> (timed: [ScheduleEvent], allDay: [ScheduleEvent]) {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        let hits = events.filter { $0.start < end && $0.displayEnd > start }
        return (hits.filter { !$0.isAllDay }, hits.filter(\.isAllDay))
    }

    func dayPlan(on day: Date) -> [DayClass] {
        let known = calendarAccess == .allowed
        let meetings = events.compactMap { event -> ClassMeeting? in
            guard !event.isAllDay, let course = course(for: event) else { return nil }
            return ClassMeeting(
                courseId: course.id,
                day: Calendar.current.startOfDay(for: event.start),
                start: event.start,
                end: event.displayEnd
            )
        }
        return LessonPlan.dayPlan(
            courses: courses.map { (id: $0.id, name: $0.name) },
            lessons: lessons,
            meetings: meetings,
            on: day,
            calendarKnown: known
        )
    }

    func outline(for courseId: Int?) -> CourseOutline? {
        guard let courseId else { return outlines.first }
        return outlines.first { $0.courseId == courseId } ?? outlines.first
    }

    func lessons(on day: Date) -> [ClassLesson] {
        dayPlan(on: day).flatMap(\.lessons)
    }

    func loadLessonNotes(for dayLessons: [ClassLesson]) async {
        let missing = dayLessons.filter { $0.pageURL != nil && lessonNotes[$0.id] == nil }
        guard !missing.isEmpty, !token.isEmpty else { return }
        let client = CanvasClient(token: token, host: host)
        let notes = await withTaskGroup(of: (String, String)?.self) { group in
            for lesson in missing {
                group.addTask {
                    guard let page = lesson.pageURL,
                          let text = await client.pagePlainText(courseId: lesson.courseId, pageURL: page)
                    else { return nil }
                    return (lesson.id, text)
                }
            }
            var found: [String: String] = [:]
            for await note in group {
                if let note { found[note.0] = note.1 }
            }
            return found
        }
        for lesson in missing where notes[lesson.id] == nil {
            lessonNotes[lesson.id] = ""
        }
        for (id, text) in notes {
            lessonNotes[id] = text
        }
    }

    func homework(dueOn day: Date) -> [HomeworkItem] {
        homework.filter { item in
            guard !item.done, let due = item.due else { return false }
            return Calendar.current.isDate(due, inSameDayAs: day)
        }
    }
}

private enum HomeworkArchive {
    private static let key = "completedHomework"

    static func load() -> [HomeworkItem] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([HomeworkItem].self, from: data)) ?? []
    }

    static func save(_ items: [HomeworkItem]) {
        let done = items.filter(\.done)
        guard let data = try? JSONEncoder().encode(done) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
