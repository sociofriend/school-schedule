import SwiftUI

struct TasksView: View {
    @Bindable var viewModel: TasksViewModel
    let store: DataStore
    /// The kid's name and grade, shown when sharing tasks or achievements with classmates.
    var sender = ""
    var grade: Int? = nil
    @State private var isAdding = false
    @State private var isShowingAchievements = false
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        isShowingAchievements = true
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                ProgressRing(progress: viewModel.progress, lineWidth: 8, tint: .white)
                                Text("⭐️").font(.title2).ambient(.twinkle)
                            }
                            .frame(width: 58, height: 58)
                            .themedPop(trigger: viewModel.starsThisWeek)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Այս շաբաթ՝ \(viewModel.starsThisWeek) աստղ")
                                    .font(.headline.bold())
                                    .foregroundStyle(.white)
                                HStack(spacing: 6) {
                                    if viewModel.streak > 0 {
                                        Label("\(viewModel.streak) օր", systemImage: "flame.fill")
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
                                EmojiText(viewModel.cheer)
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
                if viewModel.groups.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "party.popper.fill")
                                .font(.system(size: 38))
                                .foregroundStyle(.orange)
                                .themedFloat()
                            EmojiText("Ամեն ինչ արված է 🏆")
                                .font(.headline)
                            Text("Նոր անելիք ավելացրու + կոճակով։")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(viewModel.groups) { group in
                        Section(group.title) {
                            ForEach(group.tasks) { task in
                                TaskRow(title: task.title, subject: task.subject, isDone: task.isDone,
                                        dueText: viewModel.dueText(for: task)) { viewModel.toggle(task) }
                                    .swipeActions { Button("Ջնջել", role: .destructive) { viewModel.delete(task) } }
                                    .swipeActions(edge: .leading) { share(task) }
                                    .contextMenu { share(task) }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { ThemedCanvasBackground() }
            .animation(.spring, value: viewModel.remainingCount)
            .overlay { ConfettiView(trigger: viewModel.celebrations).ignoresSafeArea() }
            .navigationTitle("Անելիքներ")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        viewModel.showsCompleted.toggle()
                    } label: {
                        Label("Արվածները", systemImage: viewModel.showsCompleted ? "eye" : "eye.slash")
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline)
                    }
                    .accessibilityLabel(viewModel.showsCompleted ? "Թաքցնել կատարվածները" : "Ցույց տալ կատարվածները")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Ավելացնել", systemImage: "plus") {
                        viewModel.prepareDraft()
                        isAdding = true
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if viewModel.remainingCount > 0 {
                    EmojiText("Մնացել է՝ \(viewModel.remainingCount) 💪")
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(.regularMaterial, in: .capsule)
                        .padding(.bottom, 8)
                }
            }
            .sheet(isPresented: $isAdding) { AddTaskSheet(viewModel: viewModel) }
            .sheet(isPresented: $isShowingAchievements) {
                AchievementsSheet(
                    stats: StudentStats.load(from: store, backpackComplete: false),
                    name: sender,
                    grade: grade
                )
            }
        }
    }
}

private extension TasksView {
    func share(_ task: TaskItem) -> some View {
        let package = SharePackage(task: task, sender: sender)
        return ShareLink(item: package, message: Text(package.readableText), preview: package.preview(theme: theme)) {
            Label("Ուղարկել ընկերոջը", systemImage: "square.and.arrow.up")
        }
        .tint(.blue)
    }
}

/// New homework form, shared by Tasks and Today.
struct AddTaskSheet: View {
    @Bindable var viewModel: TasksViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Ինչ անել", text: $viewModel.draftTitle)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { focused = false }
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(TasksViewModel.quickTitles, id: \.self) { title in
                                Button(title) { viewModel.draftTitle = title }
                                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                Picker("Առարկա", selection: $viewModel.draftSubject) {
                    Text("Առանց առարկայի").tag("")
                    ForEach(viewModel.subjects, id: \.self) { Text($0).tag($0) }
                }
                .onChange(of: viewModel.draftSubject) { viewModel.subjectChanged() }
                DatePicker("Ժամկետ", selection: $viewModel.draftDue, displayedComponents: .date)
            }
            .navigationTitle("Նոր անելիք")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Չեղարկել") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Պահել") {
                        viewModel.saveDraft()
                        dismiss()
                    }
                    .disabled(viewModel.draftTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}
