import SwiftUI

struct NotesView: View {
    @Bindable var viewModel: NotesViewModel
    let store: DataStore
    @State private var path: [LessonRoute] = []
    @State private var isAdding = false
    @State private var pendingRoute: LessonRoute?
    @State private var selectedAttachment: NotePhoto?
    @Namespace private var tabHighlight
    @Environment(\.theme) private var theme

    private let mediaColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                pillTabBar
                    .padding(.horizontal)
                    .padding(.vertical, 8)

                if !viewModel.subjects.isEmpty {
                    ScrollView(.horizontal) {
                        HStack {
                            chip("Բոլորը", isOn: viewModel.subjectFilter == nil) { viewModel.subjectFilter = nil }
                            ForEach(viewModel.subjects, id: \.self) { subject in
                                chip(subject, isOn: viewModel.subjectFilter == subject) { viewModel.subjectFilter = subject }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                    }
                    .scrollIndicators(.hidden)
                }

                switch viewModel.selectedTab {
                case .notes:
                    notesList
                case .media:
                    mediaGallery
                case .files:
                    filesList
                }
            }
            .background { ThemedCanvasBackground() }
            .searchable(text: $viewModel.searchText, prompt: "Որոնել գրառումներում և ֆայլերում")
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Գրառումներ")
            .navigationDestination(for: LessonRoute.self) { LessonDetailView(store: store, route: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Նոր գրառում", systemImage: "plus", action: startAdding)
                }
            }
            // Push after the sheet is gone, so the two transitions don't collide.
            .sheet(isPresented: $isAdding, onDismiss: {
                if let route = pendingRoute { path.append(route) }
                pendingRoute = nil
            }) {
                NewNoteSheet(viewModel: viewModel) { pendingRoute = $0 }
            }
            .sheet(item: $selectedAttachment) { attachment in
                AttachmentPreviewSheet(attachment: attachment) { route in
                    path.append(route)
                }
            }
        }
    }

    private var notesList: some View {
        List {
            ForEach(viewModel.groups) { group in
                Section(group.day.armenianLongDay) {
                    ForEach(group.notes) { note in
                        NavigationLink(value: LessonRoute(day: note.day, subject: note.subject)) {
                            NoteRow(note: note)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if viewModel.groups.isEmpty {
                if viewModel.searchText.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text("Գրառումներ չկան")
                        } icon: {
                            Image(systemName: "note.text").themedFloat()
                        }
                    } description: {
                        Text("Գրիր, լուսանկարիր գրատախտակը կամ կցիր ֆայլեր։")
                    } actions: {
                        Button("Նոր գրառում", systemImage: "plus", action: startAdding)
                            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    }
                } else {
                    ContentUnavailableView.search(text: viewModel.searchText)
                }
            }
        }
    }

    private var mediaGallery: some View {
        Group {
            if viewModel.mediaItems.isEmpty {
                ContentUnavailableView {
                    Label("Մեդիա չկա", systemImage: "photo.on.rectangle.angled")
                } description: {
                    Text("Դասերին ավելացված բոլոր նկարներն ու տեսանյութերը կհայտնվեն այստեղ։")
                } actions: {
                    Button("Ավելացնել գրառում", systemImage: "plus", action: startAdding)
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: mediaColumns, spacing: 6) {
                        ForEach(viewModel.mediaItems) { item in
                            Button { selectedAttachment = item } label: {
                                MediaGridCell(item: item)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if let note = item.note {
                                    Button("Բացել դասը", systemImage: "book") {
                                        path.append(LessonRoute(day: note.day, subject: note.subject))
                                    }
                                }
                                Button("Ջնջել", systemImage: "trash", role: .destructive) {
                                    viewModel.deleteAttachment(item)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
            }
        }
    }

    private var filesList: some View {
        List {
            ForEach(viewModel.fileItems) { file in
                Button { selectedAttachment = file } label: {
                    HStack(spacing: 12) {
                        Image(systemName: MediaTools.fileSymbol(for: file))
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(SubjectStyle(subject: file.note?.subject ?? "").color.gradient,
                                        in: .rect(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(file.displayName)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            let subtitle = [file.note?.subject, file.note?.day.armenianShortDay, file.formattedSize]
                                .compactMap { $0 }
                                .filter { !$0.isEmpty }
                                .joined(separator: " · ")
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                }
                .swipeActions {
                    Button("Ջնջել", role: .destructive) { viewModel.deleteAttachment(file) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if viewModel.fileItems.isEmpty {
                ContentUnavailableView {
                    Label("Ֆայլեր չկան", systemImage: "folder")
                } description: {
                    Text("Դասերին կցված PDF-ները և փաստաթղթերը կհայտնվեն այստեղ։")
                } actions: {
                    Button("Ավելացնել գրառում", systemImage: "plus", action: startAdding)
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                }
            }
        }
    }

    private var pillTabBar: some View {
        HStack(spacing: 6) {
            ForEach(NotesViewModel.SectionTab.allCases) { tab in
                let isSelected = viewModel.selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        viewModel.selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tabSymbol(tab))
                            .font(.caption.weight(.bold))
                        Text(tabTitle(tab))
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? theme.onAccent : .primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(theme.accent.gradient)
                                .matchedGeometryEffect(id: "notesTab", in: tabHighlight)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(theme.surface, in: .capsule)
        .overlay(Capsule().strokeBorder(theme.accent.opacity(0.18), lineWidth: 1))
    }

    private func tabSymbol(_ tab: NotesViewModel.SectionTab) -> String {
        switch tab {
        case .notes: "note.text"
        case .media: "photo.on.rectangle"
        case .files: "folder.fill"
        }
    }

    private func tabTitle(_ tab: NotesViewModel.SectionTab) -> String {
        switch tab {
        case .notes: tab.rawValue
        case .media: viewModel.mediaItems.isEmpty ? tab.rawValue : "\(tab.rawValue) (\(viewModel.mediaItems.count))"
        case .files: viewModel.fileItems.isEmpty ? tab.rawValue : "\(tab.rawValue) (\(viewModel.fileItems.count))"
        }
    }

    private func startAdding() {
        viewModel.prepareDraft()
        isAdding = true
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(isOn ? nil : Color.secondary)
            .buttonBorderShape(.capsule)
    }
}

private struct MediaGridCell: View {
    let item: NotePhoto

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            GeometryReader { geo in
                if let data = item.kind == .video ? item.thumbnailData : item.imageData {
                    PhotoThumbnail(data: data, maxPixelSize: 360)
                        .frame(width: geo.size.width, height: geo.size.width)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(.quaternary)
                        .overlay { Image(systemName: "video.fill").font(.title2).foregroundStyle(.secondary) }
                }
            }
            .aspectRatio(1, contentMode: .fit)

            LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)

            HStack(spacing: 4) {
                if let subject = item.note?.subject, !subject.isEmpty {
                    Text(subject)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if item.kind == .video {
                    Image(systemName: "play.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.55), in: .circle)
                }
            }
            .padding(6)
        }
        .clipShape(.rect(cornerRadius: 10, style: .continuous))
    }
}

private struct NoteRow: View {
    let note: LessonNote

    var body: some View {
        HStack(spacing: 12) {
            if let media = note.photos.first(where: \.isMedia),
               let preview = media.kind == .video ? media.thumbnailData : media.imageData {
                PhotoThumbnail(data: preview, maxPixelSize: 160)
                    .frame(width: 44, height: 44)
                    .clipShape(.rect(cornerRadius: 8))
            } else {
                SubjectIcon(subject: note.subject, size: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(note.subject).font(.headline)
                if !note.text.isEmpty {
                    Text(note.text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer()
            let mediaCount = note.photos.filter(\.isMedia).count
            let fileCount = note.photos.filter(\.isFile).count
            HStack(spacing: 6) {
                if mediaCount > 0 {
                    Label("\(mediaCount)", systemImage: "photo").font(.caption).foregroundStyle(.secondary)
                }
                if fileCount > 0 {
                    Label("\(fileCount)", systemImage: "doc").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}
