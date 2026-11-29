import SwiftUI

struct TodayView: View {
    let viewModel: TodayViewModel
    let tasks: TasksViewModel
    let notes: NotesViewModel
    let profile: ProfileViewModel
    let store: DataStore
    var onOpenTasks: () -> Void = {}

    @State private var path: [LessonRoute] = []
    @State private var isScanning = false
    @State private var isPacking = false
    @State private var isAddingTask = false
    @State private var isAddingNote = false
    @State private var isChoosingQuickAdd = false
    @State private var isShowingAchievements = false
    @State private var isShowingClassRoom = false
    @State private var pendingNoteRoute: LessonRoute?
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header.themedRise()

                    if viewModel.hasTimetable {
                        weekStrip.themedRise(order: 1)
                        quickActionsBento.themedRise(order: 2)
                        NowCard(
                            phase: viewModel.phase,
                            lessons: viewModel.snapshot.lessons,
                            lessonsDone: viewModel.lessonsDone,
                            isToday: viewModel.isToday,
                            dayLabel: viewModel.dayLabel
                        )
                        .themedRise(order: 3)
                        lessonsTimeline.themedRise(order: 4)
                        tasksSection.themedRise(order: 5)
                    } else {
                        emptyTimetable
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background { ThemedCanvasBackground() }
            .overlay { ConfettiView(trigger: viewModel.celebrations).ignoresSafeArea() }
            .overlay {
                FloatingQuickAddButton {
                    isChoosingQuickAdd = true
                }
            }
            .confirmationDialog("Ի՞նչ ավելացնենք", isPresented: $isChoosingQuickAdd, titleVisibility: .visible) {
                Button("📚 Անելիք") { addTask() }
                Button("✏️ Գրառում") {
                    notes.prepareDraft()
                    isAddingNote = true
                }
                Button("Չեղարկել", role: .cancel) {}
            }
            .navigationTitle(viewModel.title)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LessonRoute.self) { LessonDetailView(store: store, route: $0, sender: profile.name) }
            .refreshable { viewModel.reload() }
            .sheet(isPresented: $isScanning) { ScanTimetableView(store: store) }
            .sheet(isPresented: $isPacking) { BackpackSheet(viewModel: viewModel.backpack) }
            .sheet(isPresented: $isAddingTask) { AddTaskSheet(viewModel: tasks) }
            .sheet(isPresented: $isAddingNote, onDismiss: {
                if let route = pendingNoteRoute { path.append(route) }
                pendingNoteRoute = nil
            }) {
                NewNoteSheet(viewModel: notes) { pendingNoteRoute = $0 }
            }
            .sheet(isPresented: $isShowingAchievements) {
                AchievementsSheet(
                    stats: StudentStats.load(from: store, backpackComplete: viewModel.backpack.isComplete),
                    name: profile.name,
                    grade: profile.grade
                )
            }
            .sheet(isPresented: $isShowingClassRoom) {
                ClassRoomView(dataStore: store, profile: profile)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            AvatarView(profile: profile, size: 52)
                .overlay(
                    Circle().strokeBorder(theme.accent.gradient, lineWidth: 2.5)
                )
            VStack(alignment: .leading, spacing: 2) {
                EmojiText(greetingText)
                    .font(.title2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                Text(viewModel.dayLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button {
                isShowingClassRoom = true
            } label: {
                Image(systemName: "person.3.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 36, height: 36)
                    .background(theme.surface, in: .circle)
                    .overlay(Circle().strokeBorder(theme.accent.opacity(0.3), lineWidth: 1.5))
            }
            .buttonStyle(BouncyButtonStyle())
            .accessibilityLabel("Դասարանի սենյակ")

            Button {
                isShowingAchievements = true
            } label: {
                let stats = StudentStats.load(from: store, backpackComplete: viewModel.backpack.isComplete)
                HStack(spacing: 5) {
                    Text(stats.rankEmoji)
                        .font(.caption)
                    Text("Մ\(stats.level)")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(theme.accent)
                    if tasks.streak > 0 {
                        Text("🔥\(tasks.streak)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.orange)
                    } else {
                        Text("⭐️\(tasks.starsThisWeek)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.primary)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(minHeight: 36)
                .background(theme.surface, in: .capsule)
                .overlay(Capsule().strokeBorder(theme.accent.opacity(0.35), lineWidth: 1.5))
                .shadow(color: theme.accent.opacity(0.14), radius: 6, y: 2)
            }
            .buttonStyle(BouncyButtonStyle())
            .accessibilityLabel("Իմ նվաճումները և մակարդակը")
        }
        .padding(.top, 8)
    }

    private var greetingText: String {
        let name = profile.firstName
        return "\(viewModel.greeting.title)\(name.isEmpty ? "" : ", \(name)") \(viewModel.greeting.emoji)"
    }

    // MARK: 1-Tap Week Strip

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(viewModel.weekDays, id: \.self) { date in
                let isSelected = viewModel.isSelected(date)
                let isToday = viewModel.isTodayDate(date)
                let weekday = store.calendar.component(.weekday, from: date)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        viewModel.selectDay(date)
                    }
                } label: {
                    VStack(spacing: 4) {
                        Text(Weekday.shortName(weekday))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(isSelected ? theme.onAccent.opacity(0.9) : .secondary)
                        Text(date.formatted(.dateTime.day()))
                            .font(.callout.weight(.heavy))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? theme.onAccent : .primary)
                        Circle()
                            .fill(isToday ? (isSelected ? theme.onAccent : theme.accent) : .clear)
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        isSelected
                            ? AnyShapeStyle(theme.accent.gradient)
                            : AnyShapeStyle(theme.surface),
                        in: .rect(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(isToday && !isSelected ? theme.accent.opacity(0.5) : .clear, lineWidth: 1.5)
                    )
                    .shadow(color: isSelected ? theme.accent.opacity(0.3) : .clear, radius: 6, y: 3)
                }
                .buttonStyle(BouncyButtonStyle())
            }
        }
    }

    // MARK: Quick Action Bento Tiles

    private var quickActionsBento: some View {
        HStack(spacing: 10) {
            bentoTile(
                emoji: viewModel.backpack.isComplete ? "✅" : "🎒",
                title: "Պայուսակ",
                subtitle: viewModel.backpack.items.isEmpty ? "Դատարկ" : "\(viewModel.backpack.packedCount)/\(viewModel.backpack.items.count)",
                tint: .orange,
                progress: viewModel.backpack.items.isEmpty ? nil : viewModel.backpack.progress
            ) {
                isPacking = true
            }

            bentoTile(
                emoji: "📚",
                title: "Անելիք",
                subtitle: tasks.remainingCount == 0 ? "Արված է" : "\(tasks.remainingCount) բաց",
                tint: .green
            ) {
                addTask()
            }

            bentoTile(
                emoji: "📷",
                title: "Գրառում",
                subtitle: "Նկար / նշում",
                tint: .purple
            ) {
                notes.prepareDraft()
                isAddingNote = true
            }
        }
    }

    private func bentoTile(
        emoji: String,
        title: String,
        subtitle: String,
        tint: Color,
        progress: Double? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(emoji).font(.title3)
                    Spacer(minLength: 0)
                    Image(systemName: "plus.circle.fill")
                        .font(.caption)
                        .foregroundStyle(tint.opacity(0.75))
                        .opacity(progress == nil ? 1 : 0)
                }
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(tint.opacity(0.2))
                            Capsule().fill(tint.gradient).frame(width: max(0, geo.size.width * progress))
                        }
                    }
                    .frame(height: 5)
                } else {
                    Spacer(minLength: 5)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .background(tint.opacity(0.11), in: .rect(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(BouncyButtonStyle())
    }

    // MARK: Timeline Lessons

    private var lessonsTimeline: some View {
        let timetable = store.timetable()
        let activeWeekday = store.calendar.component(.weekday, from: viewModel.snapshot.date)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionTitle(text: "Դասեր", symbol: "sparkles", tint: theme.accent)
                Spacer()
                if !viewModel.snapshot.lessons.isEmpty {
                    let dayPkg = SharePackage(weekday: activeWeekday, lessons: viewModel.snapshot.lessons,
                                              periods: timetable.periods, sender: profile.name)
                    ShareLink(item: dayPkg, message: Text(dayPkg.readableText), preview: dayPkg.preview(theme: theme)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.caption.weight(.bold))
                            .padding(7)
                            .background(theme.surface, in: .circle)
                    }
                    .accessibilityLabel("Ուղարկել օրվա դասերը")
                    Text("\(viewModel.snapshot.lessons.count) դաս")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(theme.surface, in: .capsule)
                }
            }

            if viewModel.snapshot.lessons.isEmpty {
                VStack(spacing: 8) {
                    Text("🎈").font(.largeTitle)
                    Text("Այս օրը դասեր չկան").font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
            } else {
                ForEach(Array(viewModel.snapshot.lessons.enumerated()), id: \.element.id) { index, lesson in
                    let isCurrent = lesson.period == viewModel.currentPeriod
                    let subjectColor = SubjectStyle(subject: lesson.subject).color
                    let homeworkCount = viewModel.pendingTasksBySubject[lesson.subject, default: 0]
                    let hasNote = viewModel.subjectsWithNotes.contains(lesson.subject)
                    let isLast = index == viewModel.snapshot.lessons.count - 1

                    HStack(alignment: .top, spacing: 10) {
                        // Left time rail
                        VStack(spacing: 3) {
                            Text(lesson.start?.armenianTime() ?? "\(lesson.period).")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(isCurrent ? subjectColor : .primary)
                            if let end = lesson.end {
                                Text(end.armenianTime())
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.secondary)
                            }
                            if !isLast {
                                Capsule()
                                    .fill(subjectColor.opacity(0.25))
                                    .frame(width: 2, height: 22)
                                    .padding(.top, 4)
                            }
                        }
                        .frame(width: 46)
                        .padding(.top, 10)

                        NavigationLink(value: LessonRoute(day: viewModel.snapshot.date, subject: lesson.subject)) {
                            HStack(spacing: 12) {
                                SubjectIcon(subject: lesson.subject, size: 42)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(lesson.subject)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                        if isCurrent {
                                            Text("Հիմա")
                                                .font(.caption2.weight(.heavy))
                                                .padding(.horizontal, 7).padding(.vertical, 2)
                                                .background(subjectColor, in: .capsule)
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    HStack(spacing: 8) {
                                        Text("\(lesson.period)-րդ դաս")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        if !lesson.room.isEmpty {
                                            Label(lesson.room, systemImage: "door.left.hand.open")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        if homeworkCount > 0 {
                                            Text("📚 \(homeworkCount)")
                                                .font(.caption2.weight(.bold))
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Color.orange.opacity(0.18), in: .capsule)
                                                .foregroundStyle(.orange)
                                        }
                                        if hasNote {
                                            Text("✏️")
                                                .font(.caption2)
                                        }
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(12)
                            .background {
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(theme.surface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .fill(subjectColor.opacity(isCurrent ? 0.14 : 0.06))
                                    )
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(subjectColor.opacity(isCurrent ? 0.95 : 0.25), lineWidth: isCurrent ? 2.5 : 1)
                            )
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .contextMenu {
                            let lessonPkg = SharePackage(weekday: activeWeekday, lessons: [lesson],
                                                         periods: timetable.periods, sender: profile.name)
                            ShareLink(item: lessonPkg, message: Text(lessonPkg.readableText), preview: lessonPkg.preview(theme: theme)) {
                                Label("Ուղարկել դասը ընկերոջը", systemImage: "square.and.arrow.up")
                            }
                            Button("Ավելացնել տնային", systemImage: "plus") { addTask(subject: lesson.subject) }
                        }
                    }
                }
            }
        }
    }

    private func addTask(subject: String = "") {
        tasks.prepareDraft(subject: subject)
        isAddingTask = true
    }

    // MARK: Tasks

    private var tasksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "Անելիքներ", symbol: "checklist", tint: .green)
                Spacer()
                Button("Ավելացնել", systemImage: "plus") { addTask() }
                    .labelStyle(.iconOnly)
                    .font(.title3.bold())
                    .frame(width: 40, height: 40)
                    .background(Color.green.opacity(0.16), in: .circle)
                    .foregroundStyle(.green)
                    .buttonStyle(BouncyButtonStyle())
            }
            EmojiText(viewModel.cheer).font(.subheadline).foregroundStyle(.secondary)
            if !viewModel.snapshot.tasks.isEmpty {
                VStack(spacing: 4) {
                    ForEach(viewModel.snapshot.tasks) { task in
                        let pkg = SharePackage(taskSummary: task, dueDate: viewModel.snapshot.date, sender: profile.name)
                        HStack(spacing: 6) {
                            TaskRow(title: task.title, subject: task.subject, isDone: task.isDone) {
                                withAnimation(.spring) { viewModel.toggle(task) }
                            }
                            ShareLink(item: pkg, message: Text(pkg.readableText), preview: pkg.preview(theme: theme)) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 30, height: 30)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private var emptyTimetable: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.viewfinder")
                .themedFloat()
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(theme.onAccent)
                .frame(width: 110, height: 110)
                .background(theme.accent.gradient, in: .circle)
            Text("Եկ ծանոթանանք դասացուցակիդ հետ").font(.title3.bold()).multilineTextAlignment(.center)
            EmojiText("Լուսանկարիր այն, և ես ամեն ինչ կդասավորեմ 📸")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button {
                isScanning = true
            } label: {
                Label("Սկանավորել", systemImage: "camera.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .foregroundStyle(theme.onAccent)
        }
        .frame(maxWidth: .infinity)
        .card(tint: theme.accent)
    }
}

/// Section heading with a colored symbol.
struct SectionTitle: View {
    let text: String
    let symbol: String
    var tint: Color = .accentColor

    var body: some View {
        Label {
            Text(text).font(.title3.bold())
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint).ambient(.sway)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// Draggable / swipable floating `+` button that snaps cleanly to the left or right edge.
private struct FloatingQuickAddButton: View {
    let action: () -> Void
    @Environment(\.theme) private var theme
    @State private var position: CGPoint?
    @State private var dragOffset: CGSize = .zero

    private let buttonSize: CGFloat = 52
    private let edgeInset: CGFloat = 18

    var body: some View {
        GeometryReader { geo in
            let defaultPos = CGPoint(
                x: geo.size.width - edgeInset - buttonSize / 2,
                y: geo.size.height - 26 - buttonSize / 2
            )
            let base = position ?? defaultPos
            let current = CGPoint(
                x: min(max(edgeInset + buttonSize / 2, base.x + dragOffset.width), geo.size.width - edgeInset - buttonSize / 2),
                y: min(max(72 + buttonSize / 2, base.y + dragOffset.height), geo.size.height - 16 - buttonSize / 2)
            )

            Button(action: action) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(theme.onAccent)
                    .frame(width: buttonSize, height: buttonSize)
                    .background(theme.accent.gradient, in: .circle)
                    .overlay(Circle().strokeBorder(theme.onAccent.opacity(0.28), lineWidth: 1.5))
                    .shadow(color: theme.accent.opacity(0.4), radius: 10, y: 4)
            }
            .buttonStyle(BouncyButtonStyle())
            .position(current)
            .highPriorityGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        let rawX = base.x + value.translation.width
                        let snappedX = rawX < geo.size.width / 2
                            ? edgeInset + buttonSize / 2
                            : geo.size.width - edgeInset - buttonSize / 2
                        let clampedY = min(max(72 + buttonSize / 2, base.y + value.translation.height),
                                           geo.size.height - 16 - buttonSize / 2)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            position = CGPoint(x: snappedX, y: clampedY)
                            dragOffset = .zero
                        }
                    }
            )
            .accessibilityLabel("Ավելացնել անելիք կամ գրառում")
        }
    }
}
