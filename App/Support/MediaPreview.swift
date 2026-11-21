import AVFoundation
import AVKit
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// Transferable wrapper so `PhotosPickerItem` can load videos into a temporary file URL.
struct PickedVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}

enum MediaTools {
    /// Generates a JPEG thumbnail for a video file so the gallery can show a crisp preview frame.
    static func videoThumbnail(from url: URL) async -> Data? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 600, height: 600)
        guard let cgImage = try? await generator.image(at: .zero).image else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.78)
    }

    /// Writes an attachment's data to a temporary file URL for playback, QuickLook, or sharing.
    static func tempURL(for attachment: NotePhoto) -> URL? {
        let fallbackExt: String = {
            if let type = UTType(attachment.contentTypeIdentifier), let ext = type.preferredFilenameExtension {
                return ext
            }
            switch attachment.kind {
            case .image: return "jpg"
            case .video: return "mov"
            case .file: return "bin"
            }
        }()
        let rawName = attachment.displayName
        let safeName = rawName.replacingOccurrences(of: "/", with: "_")
        let hasExt = (safeName as NSString).pathExtension.isEmpty == false
        let finalName = hasExt ? safeName : "\(safeName).\(fallbackExt)"
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Attachments", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(attachment.createdAt.timeIntervalSince1970.bitPattern)-\(finalName)")
        if !FileManager.default.fileExists(atPath: url.path) {
            do { try attachment.imageData.write(to: url, options: .atomic) } catch { return nil }
        }
        return url
    }

    /// SF Symbol representing a file's type (PDF, document, audio, archive, etc.).
    static func fileSymbol(for attachment: NotePhoto) -> String {
        let ext = (attachment.fileName as NSString).pathExtension.lowercased()
        let type = UTType(attachment.contentTypeIdentifier) ?? UTType(filenameExtension: ext)
        if type?.conforms(to: .pdf) == true { return "doc.richtext.fill" }
        if type?.conforms(to: .audio) == true { return "waveform" }
        if type?.conforms(to: .spreadsheet) == true || ["xls", "xlsx", "csv"].contains(ext) { return "tablecells.fill" }
        if type?.conforms(to: .presentation) == true || ["ppt", "pptx", "key"].contains(ext) { return "play.rectangle.fill" }
        if type?.conforms(to: .archive) == true || ["zip", "rar", "7z"].contains(ext) { return "doc.zipper" }
        if type?.conforms(to: .plainText) == true || ["doc", "docx", "rtf", "pages"].contains(ext) { return "doc.text.fill" }
        return "doc.fill"
    }
}

/// Unified viewer for images, videos, and files (with Share/Save and QuickLook support).
struct AttachmentPreviewSheet: View {
    let attachment: NotePhoto
    var onOpenLesson: ((LessonRoute) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var fileURL: URL?

    var body: some View {
        NavigationStack {
            Group {
                switch attachment.kind {
                case .image:
                    ZoomablePhotoContent(data: attachment.imageData)
                case .video:
                    if let fileURL {
                        VideoPlayer(player: AVPlayer(url: fileURL))
                            .ignoresSafeArea(edges: .bottom)
                            .background(.black)
                    } else {
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
                    }
                case .file:
                    if let fileURL {
                        QuickLookPreview(url: fileURL)
                            .ignoresSafeArea(edges: .bottom)
                    } else {
                        ContentUnavailableView("Չհաջողվեց բացել ֆայլը", systemImage: "doc.questionmark")
                    }
                }
            }
            .navigationTitle(attachment.note?.subject ?? attachment.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Փակել") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let note = attachment.note, let onOpenLesson {
                        Button("Դաս") {
                            let route = LessonRoute(day: note.day, subject: note.subject)
                            dismiss()
                            onOpenLesson(route)
                        }
                    }
                    if let fileURL {
                        ShareLink(item: fileURL) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
        .onAppear { fileURL = MediaTools.tempURL(for: attachment) }
    }
}

private struct ZoomablePhotoContent: View {
    let data: Data
    @State private var scale: CGFloat = 1

    var body: some View {
        PhotoThumbnail(data: data, maxPixelSize: 2048, contentMode: .fit)
            .scaleEffect(scale)
            .gesture(MagnifyGesture().onChanged { scale = max(1, $0.magnification) }.onEnded { _ in
                withAnimation(.spring) { scale = 1 }
            })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
    }
}

private struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> any QLPreviewItem {
            url as NSURL
        }
    }
}
