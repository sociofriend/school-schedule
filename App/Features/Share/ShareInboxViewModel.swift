import Foundation
import Observation

/// Handles received `.dasacucak` shares: auto-imports tasks, notes, and day lessons immediately,
/// and shows a confirmation sheet for full-week timetables.
@MainActor
@Observable
final class ShareInboxViewModel {
    enum TimetableMode: Hashable { case replace, merge }

    private(set) var package: SharePackage?
    /// Short toast shown when a shared task, note, or day lesson is auto-imported.
    private(set) var importedBanner: String?
    var failed = false

    // Task placement (if shown in sheet).
    var subject = ""
    var due: Date = .now
    private(set) var subjects: [String] = []

    // Timetable placement.
    var mode: TimetableMode = .replace
    var takesBellTimes = true
    private(set) var hasOwnTimetable = false

    private let store: DataStore

    init(store: DataStore) { self.store = store }

    /// Called for files opened with the app (AirDrop, Messages, Telegram, WhatsApp, Files).
    func open(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let package = try? SharePackage.decode(data),
              package.version <= SharePackage.currentVersion else {
            failed = true
            return
        }
        receive(package)
    }

    func receive(_ package: SharePackage) {
        let mine = store.timetable()
        subjects = mine.subjects
        hasOwnTimetable = !mine.isEmpty

        switch package.content {
        case .task(let task):
            let today = store.calendar.startOfDay(for: .now)
            let dueDate = task.dueDate >= today
                ? task.dueDate
                : (store.calendar.date(byAdding: .day, value: 1, to: today) ?? today)
            store.addTask(title: task.title, subject: task.subject, due: dueDate)
            showBanner("✅ Անելիքն ավելացվեց՝ \(task.title)")

        case .note(let incoming):
            let note = store.noteCreatingIfNeeded(on: incoming.day, subject: incoming.subject)
            let clean = incoming.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                if note.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    note.text = clean
                } else if !note.text.contains(clean) {
                    note.text += "\n\n" + clean
                }
            }
            for item in incoming.attachments {
                store.addAttachment(
                    item.data,
                    kind: item.kind,
                    fileName: item.fileName,
                    contentTypeIdentifier: item.contentTypeIdentifier,
                    to: note
                )
            }
            note.updatedAt = .now
            store.save()
            showBanner("✅ Գրառումը պահվեց՝ \(incoming.subject)")

        case .dayLessons(let day):
            store.upsertDayLessons(day.entries, periods: day.periods)
            let label = day.entries.count == 1 ? day.entries[0].subject : Weekday.name(day.weekday)
            showBanner("✅ Ավելացվեց դասացուցակում՝ \(label)")

        case .timetable(let timetable):
            mode = hasOwnTimetable ? .merge : .replace
            takesBellTimes = !timetable.periods.isEmpty
            self.package = package
        }
    }

    func subjectChanged() {
        guard !subject.isEmpty,
              let next = store.timetable().nextOccurrence(of: subject, after: .now, calendar: store.calendar) else { return }
        due = next
    }

    func accept() {
        guard let package else { return }
        switch package.content {
        case .task(let task):
            store.addTask(title: task.title, subject: subject, due: due)
        case .timetable(let incoming):
            let target = mode == .merge ? store.timetable().merged(with: incoming) : incoming
            store.replaceTimetable(with: target.entries, periods: mode == .merge || takesBellTimes ? target.periods : [:])
        case .note, .dayLessons:
            break
        }
        self.package = nil
    }

    func decline() { package = nil }

    private func showBanner(_ text: String) {
        importedBanner = text
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if importedBanner == text { importedBanner = nil }
        }
    }
}
