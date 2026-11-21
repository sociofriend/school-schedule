import Combine
import Foundation
import Observation

@MainActor
@Observable
final class TodayViewModel {
    private(set) var snapshot: DaySnapshot = .empty(.now)
    private(set) var isToday = true
    private(set) var isTomorrow = false
    private(set) var currentPeriod: Int?
    private(set) var hasTimetable = false
    private(set) var subjectsWithNotes: Set<String> = []
    private(set) var pendingTasksBySubject: [String: Int] = [:]
    /// School days (Mon–Fri) for the 1-tap week switcher on Today.
    private(set) var weekDays: [Date] = []
    /// Today's phase for the hero card; `nil` when showing another day or bell times are unknown.
    private(set) var phase: DayPhase?
    private(set) var lessonsDone = 0
    let backpack: BackpackViewModel
    /// Increments each time the last open task is ticked off (drives the confetti).
    private(set) var celebrations = 0

    private var selectedDateOverride: Date?
    private let store: DataStore
    @ObservationIgnored private var cancellables = Set<AnyCancellable>()

    init(store: DataStore, backpack: BackpackViewModel) {
        self.store = store
        self.backpack = backpack
        store.changes
            .merge(with: Timer.publish(every: 60, on: .main, in: .common).autoconnect().map { _ in () })
            .sink { [weak self] in self?.reload() }
            .store(in: &cancellables)
        reload()
    }

    var title: String {
        if isToday { return "Այսօր" }
        let name = Weekday.name(store.calendar.component(.weekday, from: snapshot.date))
        return isTomorrow ? "Վաղը՝ \(name)" : name
    }

    var greeting: (title: String, emoji: String) { Greeting.text() }
    var doneCount: Int { snapshot.tasks.count - snapshot.remainingTasks.count }
    var progress: Double { snapshot.tasks.isEmpty ? 0 : Double(doneCount) / Double(snapshot.tasks.count) }
    var cheer: String { Greeting.cheer(done: doneCount, total: snapshot.tasks.count) }

    var dayLabel: String {
        let name = Weekday.name(store.calendar.component(.weekday, from: snapshot.date))
        if isToday { return "Այսօր՝ \(name)" }
        if isTomorrow { return "Վաղը՝ \(name)" }
        return snapshot.date.armenianLongDay
    }

    func selectDay(_ date: Date) {
        selectedDateOverride = store.calendar.startOfDay(for: date)
        reload()
    }

    func isSelected(_ date: Date) -> Bool {
        store.calendar.isDate(date, inSameDayAs: snapshot.date)
    }

    func isTodayDate(_ date: Date) -> Bool {
        store.calendar.isDateInToday(date)
    }

    func reload(now: Date = .now) {
        let hadOpenTasks = !snapshot.remainingTasks.isEmpty
        let timetable = store.timetable()
        let focusDay = timetable.focusDay(at: now, calendar: store.calendar)
        let day = selectedDateOverride ?? focusDay

        hasTimetable = !timetable.isEmpty
        isToday = store.calendar.isDate(day, inSameDayAs: now)
        isTomorrow = store.calendar.date(byAdding: .day, value: 1, to: store.calendar.startOfDay(for: now))
            .map { store.calendar.isDate(day, inSameDayAs: $0) } ?? false

        weekDays = Self.schoolWeek(containing: focusDay, calendar: store.calendar)
        snapshot = store.snapshot(for: day)
        currentPeriod = isToday ? timetable.currentOrNextPeriod(at: now, calendar: store.calendar) : nil
        phase = isToday ? timetable.phase(at: now, calendar: store.calendar) : nil
        lessonsDone = isToday ? timetable.lessonsDone(at: now, calendar: store.calendar) : 0
        backpack.update(day: day, lessons: snapshot.lessons)
        subjectsWithNotes = Set(store.notes(on: day).map(\.subject))

        var counts: [String: Int] = [:]
        for task in snapshot.remainingTasks where !task.subject.isEmpty {
            counts[task.subject, default: 0] += 1
        }
        pendingTasksBySubject = counts

        if hadOpenTasks, snapshot.remainingTasks.isEmpty, !snapshot.tasks.isEmpty { celebrations += 1 }
    }

    func toggle(_ task: TaskSummary) { store.toggleTask(task.id) }

    /// Monday–Friday dates of the week containing `anchor`.
    private static func schoolWeek(containing anchor: Date, calendar: Calendar) -> [Date] {
        var cal = calendar
        cal.firstWeekday = 2 // Monday
        guard let weekStart = cal.dateInterval(of: .weekOfYear, for: anchor)?.start else { return [] }
        return (0..<5).compactMap { cal.date(byAdding: .day, value: $0, to: weekStart) }
    }
}
