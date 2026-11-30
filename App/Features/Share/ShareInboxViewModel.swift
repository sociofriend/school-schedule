import Foundation
import Observation

/// Handles received shares (`.dasacucak` files and share links): previews each one, suggests the matching
/// place in the recipient's own timetable (same subject, day, lesson), and saves it only on "Add".
@MainActor
@Observable
final class ShareInboxViewModel {
    enum TimetableMode: Hashable { case replace, merge }

    private(set) var package: SharePackage?
    /// Short toast shown after a share is added.
    private(set) var importedBanner: String?
    var failed = false

    // Subject + day placement (task, note).
    var subject = ""
    var due: Date = .now
    private(set) var subjects: [String] = []
    /// The sender's subject when the recipient's timetable lacks it; offered as a new subject.
    private(set) var newSubject: String?
    /// The sender's day has passed; `due` was moved to the subject's next lesson.
    private(set) var dayWasMoved = false

    // Day lessons placement.
    var weekday = 2

    // Timetable placement.
    var mode: TimetableMode = .replace
    var takesBellTimes = true
    private(set) var hasOwnTimetable = false

    private let store: DataStore

    init(store: DataStore) { self.store = store }

    /// Called for share links (universal or `dasacucak://`) and files opened with the app (AirDrop, Messages, Files).
    func open(_ url: URL) {
        if SharePackage.isLink(url) {
            guard let package = SharePackage(link: url), package.version <= SharePackage.currentVersion else {
                failed = true
                return
            }
            receive(package)
            return
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let package = try? SharePackage.decode(data),
              package.version <= SharePackage.currentVersion else {
            failed = true
            return
        }
        receive(package)
    }

    /// Prefills the suggested place, then shows the preview sheet.
    func receive(_ package: SharePackage) {
        let mine = store.timetable()
        hasOwnTimetable = !mine.isEmpty
        dayWasMoved = false

        switch package.content {
        case .task(let task):
            place(subject: task.subject, in: mine)
            let today = store.calendar.startOfDay(for: .now)
            if task.dueDate >= today {
                due = task.dueDate
            } else {
                dayWasMoved = true
                due = mine.nextOccurrence(of: subject, after: .now, calendar: store.calendar)
                    ?? store.calendar.date(byAdding: .day, value: 1, to: today) ?? today
            }

        case .note(let note):
            place(subject: note.subject, in: mine)
            due = note.day // A note belongs to the lesson it was taken in, even a past one.

        case .dayLessons(let day):
            weekday = day.weekday

        case .timetable(let timetable):
            mode = hasOwnTimetable ? .merge : .replace
            takesBellTimes = !timetable.periods.isEmpty
        }
        self.package = package
    }

    func subjectChanged() {
        guard case .task = package?.content, !subject.isEmpty,
              let next = store.timetable().nextOccurrence(of: subject, after: .now, calendar: store.calendar) else { return }
        due = next
    }

    func accept() {
        guard let package else { return }
        switch package.content {
        case .task(let task):
            store.addTask(title: task.title, subject: subject, due: due)
            showBanner("✅ Անելիքն ավելացվեց՝ \(task.title)")

        case .note(let incoming):
            save(incoming)
            showBanner("✅ Գրառումը պահվեց՝ \(subject.isEmpty ? incoming.subject : subject)")

        case .dayLessons(let day):
            let entries = day.entries.map { TimetableEntry(weekday: weekday, period: $0.period, subject: $0.subject, room: $0.room) }
            store.upsertDayLessons(entries, periods: day.periods)
            let label = entries.count == 1 ? entries[0].subject : Weekday.name(weekday)
            showBanner("✅ Ավելացվեց դասացուցակում՝ \(label)")

        case .timetable(let incoming):
            let target = mode == .merge ? store.timetable().merged(with: incoming) : incoming
            store.replaceTimetable(with: target.entries, periods: mode == .merge || takesBellTimes ? target.periods : [:])
            showBanner("✅ Դասացուցակը թարմացվեց")
        }
        self.package = nil
    }

    func decline() { package = nil }

    /// Picker options: own subjects, plus the sender's one when the recipient lacks it.
    var subjectOptions: [String] {
        subjects + (newSubject.map { [$0] } ?? [])
    }

    /// Matches the sender's subject to the recipient's spelling (case/diacritics-insensitive), else keeps it as new.
    private func place(subject incoming: String, in mine: Timetable) {
        subjects = mine.subjects
        let match = subjects.first { $0.compare(incoming, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
        subject = match ?? incoming
        newSubject = match == nil && !incoming.isEmpty ? incoming : nil
    }

    private func save(_ incoming: SharePackage.Note) {
        let note = store.noteCreatingIfNeeded(on: due, subject: subject.isEmpty ? incoming.subject : subject)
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
    }

    private func showBanner(_ text: String) {
        importedBanner = text
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if importedBanner == text { importedBanner = nil }
        }
    }
}
