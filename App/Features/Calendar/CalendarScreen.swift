import SwiftUI

/// Merged Calendar + Weekly Timetable + Schedule Editor screen.
struct CalendarScreen: View {
    enum Mode: String, CaseIterable, Identifiable {
        case calendar = "Օրացույց"
        case week = "Շաբաթվա դասացուցակ"
        var id: Self { self }
    }

    @Bindable var viewModel: CalendarViewModel
    let store: DataStore
    var sender = ""
    var grade: Int? = nil

    @State private var mode: Mode = .calendar
    @State private var isEditingSchedule = false
    @State private var isScanning = false
    @Namespace private var modeHighlight
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    modeSwitcher

                    switch mode {
                    case .calendar:
                        calendarModeContent
                    case .week:
                        weeklyScheduleContent
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background { ThemedCanvasBackground() }
            .navigationTitle("Դասացուցակ")
            .navigationDestination(for: LessonRoute.self) { LessonDetailView(store: store, route: $0, sender: sender) }
            .navigationDestination(isPresented: $isEditingSchedule) {
                TimetableEditorView(store: store, grade: grade).armenianBackButton()
            }
            .sheet(isPresented: $isScanning) { ScanTimetableView(store: store) }
            .toolbar {
                if mode == .calendar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Այսօր") {
                            withAnimation(.snappy) { viewModel.selectedDate = .now }
                        }
                        .fontWeight(.semibold)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Ներմուծել", systemImage: "doc.viewfinder") { isScanning = true }
                    Button("Խմբագրել", systemImage: "square.and.pencil") { isEditingSchedule = true }
                }
            }
        }
    }

    // MARK: Mode Switcher

    private var modeSwitcher: some View {
        HStack(spacing: 4) {
            ForEach(Mode.allCases) { item in
                let isSelected = mode == item
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) { mode = item }
                } label: {
                    Text(item.rawValue)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isSelected ? theme.onAccent : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(theme.accent.gradient)
                                    .matchedGeometryEffect(id: "calMode", in: modeHighlight)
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

    // MARK: Calendar + Selected Day

    private var calendarModeContent: some View {
        let timetable = store.timetable()
        let selectedWeekday = store.calendar.component(.weekday, from: viewModel.selectedDate)

        return VStack(alignment: .leading, spacing: 16) {
            MonthCalendarView(
                selection: $viewModel.selectedDate,
                marks: viewModel.marks,
                schoolWeekdays: viewModel.schoolWeekdays
            )
            .padding(14)
            .background(theme.surface, in: .rect(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(theme.accent.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 8, y: 3)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(viewModel.selectedDate.armenianLongDay)
                        .font(.title3.bold())
                    Spacer()
                    if !viewModel.snapshot.lessons.isEmpty {
                        let dayPkg = SharePackage(weekday: selectedWeekday, lessons: viewModel.snapshot.lessons,
                                                  periods: timetable.periods, sender: sender)
                        ShareLink(item: dayPkg, message: Text(dayPkg.readableText), preview: dayPkg.preview(theme: theme)) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                                .padding(8)
                                .background(theme.surface, in: .circle)
                        }
                        Text("\(viewModel.snapshot.lessons.count) դաս")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(theme.surface, in: .capsule)
                    }
                }

                if viewModel.snapshot.lessons.isEmpty {
                    HStack(spacing: 12) {
                        Text("🎈").font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Այս օրը դասեր չկան").font(.subheadline.weight(.semibold))
                            Button("Խմբագրել դասացուցակը") { isEditingSchedule = true }
                                .font(.caption.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(theme.surface, in: .rect(cornerRadius: 18, style: .continuous))
                } else {
                    ForEach(viewModel.snapshot.lessons) { lesson in
                        let subjectColor = SubjectStyle(subject: lesson.subject).color
                        let lessonPkg = SharePackage(weekday: selectedWeekday, lessons: [lesson],
                                                     periods: timetable.periods, sender: sender)
                        NavigationLink(value: LessonRoute(day: viewModel.snapshot.date, subject: lesson.subject)) {
                            HStack(spacing: 12) {
                                LessonRow(lesson: lesson, hasNote: viewModel.subjectsWithNotes.contains(lesson.subject))
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(12)
                            .background {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(theme.surface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(subjectColor.opacity(0.06))
                                    )
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(subjectColor.opacity(0.22), lineWidth: 1)
                            )
                        }
                        .buttonStyle(BouncyButtonStyle())
                        .contextMenu {
                            ShareLink(item: lessonPkg, message: Text(lessonPkg.readableText), preview: lessonPkg.preview(theme: theme)) {
                                Label("Ուղարկել դասը ընկերոջը", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }

            if !viewModel.snapshot.tasks.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: "Անելիքներ", symbol: "checklist", tint: .green)
                    VStack(spacing: 4) {
                        ForEach(viewModel.snapshot.tasks) { task in
                            let pkg = SharePackage(taskSummary: task, dueDate: viewModel.snapshot.date, sender: sender)
                            HStack {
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
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
                }
            }
        }
    }

    // MARK: Full 5-Day Weekly Timetable View

    private var weeklyScheduleContent: some View {
        let timetable = store.timetable()
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(store.activeSchoolYear) ուս. տարի")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !timetable.isEmpty {
                    let pkg = SharePackage(sender: sender, content: .timetable(timetable))
                    ShareLink(item: pkg, message: Text(pkg.readableText), preview: pkg.preview(theme: theme)) {
                        Label("Ուղարկել ամբողջը", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.bold))
                    }
                }
            }

            ForEach(Weekday.schoolWeek, id: \.self) { weekday in
                let entries = timetable.entries.filter { $0.weekday == weekday }.sorted { $0.period < $1.period }
                let daySlots = entries.map { entry in
                    LessonSlot(period: entry.period, subject: entry.subject, room: entry.room, start: nil, end: nil)
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(Weekday.name(weekday))
                            .font(.headline.bold())
                        Spacer()
                        if !entries.isEmpty {
                            let dayPkg = SharePackage(weekday: weekday, lessons: daySlots, periods: timetable.periods, sender: sender)
                            ShareLink(item: dayPkg, message: Text(dayPkg.readableText), preview: dayPkg.preview(theme: theme)) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            Text("\(entries.count) դաս")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if entries.isEmpty {
                        Text("Դասեր չկան").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(entries, id: \.self) { entry in
                            HStack(spacing: 10) {
                                Text("\(entry.period).")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20, alignment: .trailing)
                                SubjectIcon(subject: entry.subject, size: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.subject).font(.subheadline.weight(.semibold))
                                    if !entry.room.isEmpty {
                                        Text(entry.room).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 0)
                                if let range = timetable.periods[entry.period] {
                                    Text(PeriodRange.format(range.start))
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .background(theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(theme.accent.opacity(0.14), lineWidth: 1)
                )
            }

            Button {
                isEditingSchedule = true
            } label: {
                Label("Խմբագրել դասացուցակը", systemImage: "square.and.pencil")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(theme.accent.gradient, in: .rect(cornerRadius: 16, style: .continuous))
                    .foregroundStyle(theme.onAccent)
            }
            .buttonStyle(BouncyButtonStyle())
        }
    }
}
