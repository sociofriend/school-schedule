import Combine
import Foundation
import Observation

@MainActor
@Observable
final class NotesViewModel {
    enum SectionTab: String, CaseIterable, Identifiable {
        case notes = "Գրառումներ"
        case media = "Մեդիա"
        case files = "Ֆայլեր"
        var id: Self { self }
    }

    struct DayGroup: Identifiable {
        var id: Date { day }
        let day: Date
        let notes: [LessonNote]
    }

    var selectedTab: SectionTab = .notes
    var searchText = "" {
        didSet { searchChanges.send(searchText) }
    }
    var subjectFilter: String? {
        didSet { apply() }
    }
    private(set) var groups: [DayGroup] = []
    private(set) var mediaItems: [NotePhoto] = []
    private(set) var fileItems: [NotePhoto] = []
    private(set) var subjects: [String] = []
    /// Subjects from the timetable, for the new-note picker.
    private(set) var timetableSubjects: [String] = []

    // Draft for the new-note sheet.
    var draftSubject = ""
    var draftDay: Date = .now

    private let store: DataStore
    private var allNotes: [LessonNote] = []
    private var allAttachments: [NotePhoto] = []
    @ObservationIgnored private let searchChanges = PassthroughSubject<String, Never>()
    @ObservationIgnored private var cancellables = Set<AnyCancellable>()

    init(store: DataStore) {
        self.store = store
        store.changes
            .sink { [weak self] in self?.reload() }
            .store(in: &cancellables)
        searchChanges
            .debounce(for: .milliseconds(250), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] _ in self?.apply() }
            .store(in: &cancellables)
        reload()
    }

    func reload() {
        allNotes = store.allNotes()
        allAttachments = store.allAttachments()
        timetableSubjects = store.timetable().subjects
        subjects = Array(Set(allNotes.map(\.subject))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        apply()
    }

    func deleteAttachment(_ attachment: NotePhoto) {
        store.deletePhoto(attachment)
        reload()
    }

    /// Defaults to the lesson running now or next today, or today's last lesson after school (when notes get written).
    func prepareDraft(now: Date = .now) {
        let calendar = store.calendar
        let today = store.timetable().slots(on: now, calendar: calendar)
        let lesson = today.first { ($0.end ?? .distantPast) > now } ?? today.last
        draftSubject = lesson?.subject ?? timetableSubjects.first ?? ""
        draftDay = now
    }

    var draftRoute: LessonRoute? {
        let subject = draftSubject.trimmingCharacters(in: .whitespacesAndNewlines)
        return subject.isEmpty ? nil : LessonRoute(day: store.calendar.startOfDay(for: draftDay), subject: subject)
    }

    private func apply() {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let filteredNotes = allNotes.filter { note in
            (subjectFilter == nil || note.subject == subjectFilter)
                && (query.isEmpty || note.subject.localizedStandardContains(query) || note.text.localizedStandardContains(query))
        }
        groups = Dictionary(grouping: filteredNotes, by: \.day)
            .map { DayGroup(day: $0.key, notes: $0.value.sorted { $0.subject < $1.subject }) }
            .sorted { $0.day > $1.day }

        let filteredAttachments = allAttachments.filter { item in
            let subject = item.note?.subject ?? ""
            let matchesSubject = subjectFilter == nil || subject == subjectFilter
            let matchesQuery = query.isEmpty
                || subject.localizedStandardContains(query)
                || item.displayName.localizedStandardContains(query)
            return matchesSubject && matchesQuery
        }
        mediaItems = filteredAttachments.filter(\.isMedia)
        fileItems = filteredAttachments.filter(\.isFile)
    }
}
