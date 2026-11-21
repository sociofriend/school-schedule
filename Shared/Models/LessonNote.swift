import Foundation
import SwiftData

/// Notes and attachments (photos, videos, files) for one subject on one day.
@Model
final class LessonNote {
    /// Start of day.
    var day: Date
    var subject: String
    var text: String
    var updatedAt: Date
    @Relationship(deleteRule: .cascade, inverse: \NotePhoto.note)
    var photos: [NotePhoto] = []

    init(day: Date, subject: String, text: String = "") {
        self.day = day
        self.subject = subject
        self.text = text
        self.updatedAt = .now
    }

    var isEmpty: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && photos.isEmpty
    }
}

/// Kind of attachment stored on a lesson note.
enum AttachmentKind: String, Codable, Hashable {
    case image
    case video
    case file
}

/// Media or file attachment belonging to a `LessonNote`.
/// Keeps the original `NotePhoto` model name for seamless SwiftData lightweight migration.
@Model
final class NotePhoto {
    @Attribute(.externalStorage) var imageData: Data
    var createdAt: Date
    var note: LessonNote?
    /// "image", "video", or "file". Defaults to "image" for legacy photo records.
    var kindRaw: String = "image"
    /// Original filename (used for videos and files).
    var fileName: String = ""
    /// UTType identifier (e.g. "com.adobe.pdf", "public.mpeg-4").
    var contentTypeIdentifier: String = ""
    /// Optional JPEG preview thumbnail (generated for videos).
    @Attribute(.externalStorage) var thumbnailData: Data? = nil

    init(
        imageData: Data,
        kind: AttachmentKind = .image,
        fileName: String = "",
        contentTypeIdentifier: String = "",
        thumbnailData: Data? = nil
    ) {
        self.imageData = imageData
        self.createdAt = .now
        self.kindRaw = kind.rawValue
        self.fileName = fileName
        self.contentTypeIdentifier = contentTypeIdentifier
        self.thumbnailData = thumbnailData
    }

    var kind: AttachmentKind {
        AttachmentKind(rawValue: kindRaw) ?? .image
    }

    var isMedia: Bool { kind == .image || kind == .video }
    var isFile: Bool { kind == .file }

    var displayName: String {
        if !fileName.isEmpty { return fileName }
        switch kind {
        case .image: return "Լուսանկար.jpg"
        case .video: return "Տեսանյութ.mov"
        case .file: return "Ֆայլ"
        }
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(imageData.count), countStyle: .file)
    }
}
