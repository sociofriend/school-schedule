import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

struct LessonDetailView: View {
    @State private var viewModel: LessonDetailViewModel
    let sender: String
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isCameraPresented = false
    @State private var isFilePickerPresented = false
    @State private var selectedAttachment: NotePhoto?
    @FocusState private var isTaskFieldFocused: Bool
    @Environment(\.theme) private var theme

    init(store: DataStore, route: LessonRoute, sender: String = "") {
        _viewModel = State(initialValue: LessonDetailViewModel(store: store, route: route))
        self.sender = sender
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        let subjectColor = SubjectStyle(subject: viewModel.title).color
        Form {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 14) {
                        SubjectIcon(subject: viewModel.title, size: 52)
                            .overlay(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(.white.opacity(0.45), lineWidth: 1.5)
                            )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(viewModel.title)
                                .font(.title3.bold())
                                .foregroundStyle(.white)
                            Text(viewModel.dateText)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white.opacity(0.88))
                        }
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 8) {
                        if VNDocumentCameraViewController.isSupported {
                            Button { isCameraPresented = true } label: {
                                Label("Գրատախտակ", systemImage: "camera.fill")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity, minHeight: 36)
                                    .padding(.horizontal, 6)
                                    .background(.white.opacity(0.22), in: .capsule)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                        PhotosPicker(selection: $pickerItems, matching: .any(of: [.images, .videos])) {
                            Label("Մեդիա", systemImage: "photo.fill")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .padding(.horizontal, 6)
                                .background(.white.opacity(0.22), in: .capsule)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        Button { isFilePickerPresented = true } label: {
                            Label("Ֆայլ", systemImage: "doc.fill")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .padding(.horizontal, 6)
                                .background(.white.opacity(0.22), in: .capsule)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .background(
                    LinearGradient(colors: [subjectColor, subjectColor.opacity(0.75)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 20, style: .continuous)
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("✏️ Գրառում") {
                TextField("Ինչ անցանք, կարևոր նշումներ…", text: $viewModel.noteText, axis: .vertical)
                    .lineLimit(4...)
            }

            Section("📷 Մեդիա և ֆայլեր") {
                if !viewModel.media.isEmpty {
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 10) {
                            ForEach(viewModel.media) { item in
                                Button { selectedAttachment = item } label: {
                                    ZStack(alignment: .bottomTrailing) {
                                        if let preview = item.kind == .video ? item.thumbnailData : item.imageData {
                                            PhotoThumbnail(data: preview)
                                                .frame(width: 96, height: 96)
                                                .clipShape(.rect(cornerRadius: 10))
                                        } else {
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(.quaternary)
                                                .frame(width: 96, height: 96)
                                                .overlay { Image(systemName: "video.fill").font(.title2).foregroundStyle(.secondary) }
                                        }
                                        if item.kind == .video {
                                            Image(systemName: "play.circle.fill")
                                                .font(.title3)
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.65))
                                                .padding(6)
                                        }
                                    }
                                }
                                .contextMenu {
                                    Button("Ջնջել", systemImage: "trash", role: .destructive) { viewModel.delete(item) }
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                ForEach(viewModel.files) { file in
                    Button { selectedAttachment = file } label: {
                        HStack(spacing: 12) {
                            Image(systemName: MediaTools.fileSymbol(for: file))
                                .font(.title3)
                                .foregroundStyle(.tint)
                                .frame(width: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.displayName).font(.subheadline.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                                Text(file.formattedSize).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .swipeActions {
                        Button("Ջնջել", role: .destructive) { viewModel.delete(file) }
                    }
                }

                if VNDocumentCameraViewController.isSupported {
                    Button("Լուսանկարել գրատախտակը", systemImage: "camera") { isCameraPresented = true }
                }
                PhotosPicker(selection: $pickerItems, matching: .any(of: [.images, .videos])) {
                    Label("Ընտրել նկար կամ տեսանյութ", systemImage: "photo.on.rectangle")
                }
                Button("Կցել ֆայլ (PDF, փաստաթուղթ…)", systemImage: "doc.badge.plus") {
                    isFilePickerPresented = true
                }
            }

            Section("📚 Տնային") {
                ForEach(viewModel.tasks) { task in
                    let taskPkg = SharePackage(task: task, sender: sender)
                    TaskRow(title: task.title, subject: "", isDone: task.isDone,
                            dueText: task.dueDate.armenianShortDay) { viewModel.toggle(task) }
                        .swipeActions { Button("Ջնջել", role: .destructive) { viewModel.delete(task) } }
                        .swipeActions(edge: .leading) {
                            ShareLink(item: taskPkg, message: Text(taskPkg.readableText), preview: taskPkg.preview(theme: theme)) {
                                Label("Ուղարկել", systemImage: "square.and.arrow.up")
                            }
                            .tint(.blue)
                        }
                }
                TextField("Նոր տնային", text: $viewModel.newTaskTitle)
                    .focused($isTaskFieldFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        viewModel.addTask()
                        isTaskFieldFocused = false
                    }
                DatePicker("Հանձնել", selection: $viewModel.newTaskDue, displayedComponents: .date)
                Button("Ավելացնել", systemImage: "plus", action: viewModel.addTask)
                    .disabled(viewModel.newTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Դաս")
        .navigationBarTitleDisplayMode(.inline)
        .armenianBackButton()
        .keyboardDismissable()
        .tint(SubjectStyle(subject: viewModel.title).color)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let pkg = viewModel.shareNotePackage(sender: sender)
                ShareLink(item: pkg, message: Text(pkg.readableText), preview: pkg.preview(theme: theme)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Ուղարկել գրառումը ընկերոջը")
            }
        }
        .fullScreenCover(isPresented: $isCameraPresented) {
            DocumentScannerView { viewModel.addPhotos($0) }.ignoresSafeArea()
        }
        .fileImporter(isPresented: $isFilePickerPresented, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                Task {
                    for url in urls { await viewModel.addFile(from: url) }
                }
            }
        }
        .sheet(item: $selectedAttachment) { AttachmentPreviewSheet(attachment: $0) }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if let video = try? await item.loadTransferable(type: PickedVideo.self) {
                        await viewModel.addVideo(from: video.url)
                    } else if let data = try? await item.loadTransferable(type: Data.self) {
                        viewModel.addPhotoData(data)
                    }
                }
                pickerItems = []
            }
        }
        .onDisappear(perform: viewModel.finish)
    }
}
