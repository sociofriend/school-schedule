import Combine
import Foundation
import Observation
import UIKit
import UniformTypeIdentifiers

@MainActor
@Observable
final class LessonDetailViewModel {
    let route: LessonRoute
    var noteText: String {
        didSet { textChanges.send(noteText) }
    }
    private(set) var photos: [NotePhoto] = []
    private(set) var tasks: [TaskItem] = []
    var newTaskTitle = ""
    var newTaskDue: Date

    private let store: DataStore
    private let note: LessonNote
    @ObservationIgnored private let textChanges = PassthroughSubject<String, Never>()
    @ObservationIgnored private var cancellables = Set<AnyCancellable>()

    init(store: DataStore, route: LessonRoute) {
        self.store = store
        self.route = route
        let note = store.noteCreatingIfNeeded(on: route.day, subject: route.subject)
        self.note = note
        self.noteText = note.text
        self.newTaskDue = store.timetable().nextOccurrence(of: route.subject, after: route.day, calendar: store.calendar)
            ?? store.calendar.date(byAdding: .day, value: 1, to: route.day) ?? route.day

        textChanges
            .debounce(for: .milliseconds(600), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] in self?.persist(text: $0) }
            .store(in: &cancellables)
        reload()
    }

    var title: String { route.subject }
    var dateText: String { route.day.armenianLongDay }

    func shareNotePackage(sender: String) -> SharePackage {
        persist(text: noteText)
        return SharePackage(note: note, sender: sender)
    }

    func reload() {
        photos = note.photos.sorted { $0.createdAt < $1.createdAt }
        tasks = store.tasks(subject: route.subject, around: route.day)
    }

    var media: [NotePhoto] { photos.filter(\.isMedia) }
    var files: [NotePhoto] { photos.filter(\.isFile) }

    func addPhotos(_ images: [UIImage]) {
        for image in images {
            guard let data = ImageTools.jpegData(from: image) else { continue }
            store.addAttachment(data, kind: .image, contentTypeIdentifier: UTType.jpeg.identifier, to: note)
        }
        reload()
    }

    func addPhotoData(_ data: Data) {
        guard let image = UIImage(data: data) else { return }
        addPhotos([image])
    }

    func addVideo(from url: URL) async {
        defer { try? FileManager.default.removeItem(at: url) }
        guard let data = try? Data(contentsOf: url) else { return }
        let thumbnail = await MediaTools.videoThumbnail(from: url)
        let ext = url.pathExtension.isEmpty ? "mov" : url.pathExtension
        let typeId = UTType(filenameExtension: ext)?.identifier ?? UTType.movie.identifier
        store.addAttachment(
            data,
            kind: .video,
            fileName: url.lastPathComponent,
            contentTypeIdentifier: typeId,
            thumbnailData: thumbnail,
            to: note
        )
        reload()
    }

    func addFile(from url: URL) async {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        let ext = url.pathExtension
        let type = UTType(filenameExtension: ext)
        if type?.conforms(to: .image) == true, let image = UIImage(data: data) {
            addPhotos([image])
            return
        }
        if type?.conforms(to: .movie) == true || type?.conforms(to: .video) == true {
            let thumbnail = await MediaTools.videoThumbnail(from: url)
            store.addAttachment(
                data,
                kind: .video,
                fileName: url.lastPathComponent,
                contentTypeIdentifier: type?.identifier ?? UTType.movie.identifier,
                thumbnailData: thumbnail,
                to: note
            )
            reload()
            return
        }
        store.addAttachment(
            data,
            kind: .file,
            fileName: url.lastPathComponent,
            contentTypeIdentifier: type?.identifier ?? UTType.data.identifier,
            to: note
        )
        reload()
    }

    func delete(_ photo: NotePhoto) {
        store.deletePhoto(photo)
        reload()
    }

    func addTask() {
        guard store.addTask(title: newTaskTitle, subject: route.subject, due: newTaskDue, assignedOn: route.day) != nil else { return }
        newTaskTitle = ""
        reload()
    }

    func toggle(_ task: TaskItem) {
        store.toggle(task)
        reload()
    }

    func delete(_ task: TaskItem) {
        store.delete(task)
        reload()
    }

    /// Call on disappear: flushes pending text and drops an empty note.
    func finish() {
        persist(text: noteText)
        store.pruneIfEmpty(note)
    }

    private func persist(text: String) {
        guard note.modelContext != nil, note.text != text else { return }
        note.text = text
        note.updatedAt = .now
        store.save()
    }
}
