import SwiftUI

/// Unified page combining Tasks, Notes, Media, and Files with a top pill tab bar.
struct StudyHubView: View {
    enum TopTab: String, CaseIterable, Identifiable {
        case tasks = "Անելիքներ"
        case notes = "Գրառումներ"
        case media = "Մեդիա"
        case files = "Ֆայլեր"
        var id: Self { self }
    }

    @Bindable var tasks: TasksViewModel
    @Bindable var notes: NotesViewModel
    let store: DataStore
    var sender = ""
    var grade: Int? = nil

    @State private var selectedTab: TopTab = .tasks
    @State private var path: [LessonRoute] = []
    @State private var isAddingTask = false
    @State private var isAddingNote = false
    @State private var isShowingAchievements = false
    @State private var pendingRoute: LessonRoute?
    @State private var selectedAttachment: NotePhoto?
    @Namespace private var tabHighlight
    @Environment(\.theme) private var theme

    private let mediaColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                topTabBar
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)

                if selectedTab != .tasks && !notes.subjects.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            filterChip("Բոլորը", isOn: notes.subjectFilter == nil) { notes.subjectFilter = nil }
                            ForEach(notes.subjects, id: \.self) { subject in
                                filterChip(subject, isOn: notes.subjectFilter == subject) { notes.subjectFilter = subject }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                    }
                    .scrollIndicators(.hidden)
                }

                switch selectedTab {
                case .tasks: tasksContent
                case .notes: notesContent
                case .media: mediaContent
                case .files: filesContent
                }
            }
            .background { ThemedCanvasBackground() }
            .navigationTitle(selectedTab.rawValue)
            .navigationDestination(for: LessonRoute.self) { LessonDetailView(store: store, route: $0, sender: sender) }
            .toolbar {
                if selectedTab == .tasks {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            tasks.showsCompleted.toggle()
                        } label: {
                            Label("Արվածները", systemImage: tasks.showsCompleted ? "eye" : "eye.slash")
                                .labelStyle(.titleAndIcon)
                                .font(.subheadline)
                        }
                        .accessibilityLabel(tasks.showsCompleted ? "Թաքցնել կատարվածները" : "Ցույց տալ կատարվածները")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(selectedTab == .tasks ? "Նոր անելիք" : "Նոր գրառում", systemImage: "plus") {
                        if selectedTab == .tasks {
                            tasks.prepareDraft()
                            isAddingTask = true
                        } else {
                            notes.prepareDraft()
                            isAddingNote = true
                        }
                    }
                }
            }
            .sheet(isPresented: $isAddingTask) { AddTaskSheet(viewModel: tasks) }
            .sheet(isPresented: $isAddingNote, onDismiss: {
                if let route = pendingRoute { path.append(route) }
                pendingRoute = nil
            }) {
                NewNoteSheet(viewModel: notes) { pendingRoute = $0 }
            }
            .sheet(isPresented: $isShowingAchievements) {
                AchievementsSheet(
                    stats: StudentStats.load(from: store, backpackComplete: false),
                    name: sender,
                    grade: grade
                )
            }
            .sheet(item: $selectedAttachment) { attachment in
                AttachmentPreviewSheet(attachment: attachment) { route in
                    path.append(route)
                }
            }
        }
    }

    // MARK: Top Tab Bar

    private var topTabBar: some View {
        HStack(spacing: 4) {
            ForEach(TopTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tabLabel(tab))
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(isSelected ? theme.onAccent : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .padding(.horizontal, 4)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(theme.accent.gradient)
                                    .matchedGeometryEffect(id: "studyTab", in: tabHighlight)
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

    private func tabLabel(_ tab: TopTab) -> String {
        switch tab {
        case .tasks: tasks.remainingCount > 0 ? "Անելիք (\(tasks.remainingCount))" : "Անելիք"
        case .notes: "Գրառում"
        case .media: notes.mediaItems.isEmpty ? "Մեդիա" : "Մեդիա (\(notes.mediaItems.count))"
        case .files: notes.fileItems.isEmpty ? "Ֆայլեր" : "Ֆայլեր (\(notes.fileItems.count))"
        }
    }

    // MARK: Tasks Tab

    private var tasksContent: some View {
        List {
            Section {
                Button {
                    isShowingAchievements = true
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            ProgressRing(progress: tasks.progress, lineWidth: 8, tint: .white)
                            Text("⭐️").font(.title2).ambient(.twinkle)
                        }
                        .frame(width: 56, height: 56)
                        .themedPop(trigger: tasks.starsThisWeek)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Այս շաբաթ՝ \(tasks.starsThisWeek) աստղ")
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                            HStack(spacing: 6) {
                                if tasks.streak > 0 {
                                    Label("\(tasks.streak) օր", systemImage: "flame.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(.white.opacity(0.22), in: .capsule)
                                }
                                Label("Մրցանակներ", systemImage: "trophy.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(.white.opacity(0.22), in: .capsule)
                            }
                            EmojiText(tasks.cheer)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.92))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .padding(16)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.96, green: 0.56, blue: 0.14), Color(red: 0.92, green: 0.34, blue: 0.42)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: .rect(cornerRadius: 20, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine)
            }

            if tasks.groups.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "party.popper.fill")
                            .font(.system(size: 38))
                            .foregroundStyle(.orange)
                            .themedFloat()
                        EmojiText("Ամեն ինչ արված է 🏆").font(.headline)
                        Text("Նոր անելիք ավելացրու + կոճակով։")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                }
                .listRowBackground(Color.clear)
            } else {
                ForEach(tasks.groups) { group in
                    Section(group.title) {
                        ForEach(group.tasks) { task in
                            HStack(spacing: 8) {
                                TaskRow(title: task.title, subject: task.subject, isDone: task.isDone,
                                        dueText: tasks.dueText(for: task)) { tasks.toggle(task) }
                                shareTaskLink(task, iconOnly: true)
                            }
                            .swipeActions { Button("Ջնջել", role: .destructive) { tasks.delete(task) } }
                            .swipeActions(edge: .leading) { shareTaskLink(task, iconOnly: false) }
                            .contextMenu { shareTaskLink(task, iconOnly: false) }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .animation(.spring, value: tasks.remainingCount)
        .overlay { ConfettiView(trigger: tasks.celebrations).ignoresSafeArea() }
        .safeAreaInset(edge: .bottom) {
            if tasks.remainingCount > 0 {
                EmojiText("Մնացել է՝ \(tasks.remainingCount) 💪")
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.regularMaterial, in: .capsule)
                    .padding(.bottom, 8)
            }
        }
    }

    // MARK: Notes Tab

    private var notesContent: some View {
        List {
            ForEach(notes.groups) { group in
                Section(group.day.armenianLongDay) {
                    ForEach(group.notes) { note in
                        NavigationLink(value: LessonRoute(day: note.day, subject: note.subject)) {
                            HubNoteRow(note: note)
                        }
                        .swipeActions(edge: .leading) { shareNoteLink(note) }
                        .contextMenu { shareNoteLink(note) }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .searchable(text: $notes.searchText, prompt: "Որոնել գրառումներում և ֆայլերում")
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if notes.groups.isEmpty {
                if notes.searchText.isEmpty {
                    ContentUnavailableView {
                        Label { Text("Գրառումներ չկան") } icon: { Image(systemName: "note.text").themedFloat() }
                    } description: {
                        Text("Գրիր, լուսանկարիր գրատախտակը կամ կցիր ֆայլեր։")
                    } actions: {
                        Button("Նոր գրառում", systemImage: "plus") {
                            notes.prepareDraft()
                            isAddingNote = true
                        }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    }
                } else {
                    ContentUnavailableView.search(text: notes.searchText)
                }
            }
        }
    }

    // MARK: Media Tab

    private var mediaContent: some View {
        Group {
            if notes.mediaItems.isEmpty {
                ContentUnavailableView {
                    Label("Մեդիա չկա", systemImage: "photo.on.rectangle.angled")
                } description: {
                    Text("Դասերին ավելացված բոլոր նկարներն ու տեսանյութերը կհայտնվեն այստեղ։")
                } actions: {
                    Button("Ավելացնել գրառում", systemImage: "plus") {
                        notes.prepareDraft()
                        isAddingNote = true
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: mediaColumns, spacing: 8) {
                        ForEach(notes.mediaItems) { item in
                            Button { selectedAttachment = item } label: {
                                HubMediaCell(item: item)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if let note = item.note {
                                    Button("Բացել դասը", systemImage: "book") {
                                        path.append(LessonRoute(day: note.day, subject: note.subject))
                                    }
                                    shareNoteLink(note)
                                }
                                Button("Ջնջել", systemImage: "trash", role: .destructive) {
                                    notes.deleteAttachment(item)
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

    // MARK: Files Tab

    private var filesContent: some View {
        List {
            ForEach(notes.fileItems) { file in
                Button { selectedAttachment = file } label: {
                    HStack(spacing: 12) {
                        Image(systemName: MediaTools.fileSymbol(for: file))
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(SubjectStyle(subject: file.note?.subject ?? "").color.gradient,
                                        in: .rect(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(file.displayName).font(.headline).foregroundStyle(.primary).lineLimit(1)
                            let subtitle = [file.note?.subject, file.note?.day.armenianShortDay, file.formattedSize]
                                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                            Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                }
                .swipeActions {
                    Button("Ջնջել", role: .destructive) { notes.deleteAttachment(file) }
                }
                .swipeActions(edge: .leading) {
                    if let note = file.note { shareNoteLink(note) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .overlay {
            if notes.fileItems.isEmpty {
                ContentUnavailableView {
                    Label("Ֆայլեր չկան", systemImage: "folder")
                } description: {
                    Text("Դասերին կցված PDF-ները և փաստաթղթերը կհայտնվեն այստեղ։")
                } actions: {
                    Button("Ավելացնել գրառում", systemImage: "plus") {
                        notes.prepareDraft()
                        isAddingNote = true
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                }
            }
        }
    }

    // MARK: Sharing Helpers

    @ViewBuilder
    private func shareTaskLink(_ task: TaskItem, iconOnly: Bool) -> some View {
        let package = SharePackage(task: task, sender: sender)
        ShareLink(item: package, message: Text(package.readableText), preview: package.preview(theme: theme)) {
            if iconOnly {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
            } else {
                Label("Ուղարկել ընկերոջը", systemImage: "square.and.arrow.up")
            }
        }
        .buttonStyle(.borderless)
        .tint(.blue)
    }

    private func shareNoteLink(_ note: LessonNote) -> some View {
        let package = SharePackage(note: note, sender: sender)
        return ShareLink(item: package, message: Text(package.readableText), preview: package.preview(theme: theme)) {
            Label("Ուղարկել ընկերոջը", systemImage: "square.and.arrow.up")
        }
        .tint(.blue)
    }

    private func filterChip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(isOn ? nil : Color.secondary)
            .buttonBorderShape(.capsule)
    }
}

private struct HubMediaCell: View {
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
                    Text(subject).font(.caption2.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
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

private struct HubNoteRow: View {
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
                if mediaCount > 0 { Label("\(mediaCount)", systemImage: "photo").font(.caption).foregroundStyle(.secondary) }
                if fileCount > 0 { Label("\(fileCount)", systemImage: "doc").font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}
