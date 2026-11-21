import SwiftUI

struct CalendarScreen: View {
    @Bindable var viewModel: CalendarViewModel
    let store: DataStore
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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

                    // Selected day lessons
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(viewModel.selectedDate.armenianLongDay)
                                .font(.title3.bold())
                            Spacer()
                            if !viewModel.snapshot.lessons.isEmpty {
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
                                Text("Այս օրը դասեր չկան")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(theme.surface, in: .rect(cornerRadius: 18, style: .continuous))
                        } else {
                            ForEach(viewModel.snapshot.lessons) { lesson in
                                let subjectColor = SubjectStyle(subject: lesson.subject).color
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
                            }
                        }
                    }

                    // Selected day tasks
                    if !viewModel.snapshot.tasks.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(text: "Անելիքներ", symbol: "checklist", tint: .green)
                            VStack(spacing: 4) {
                                ForEach(viewModel.snapshot.tasks) { task in
                                    TaskRow(title: task.title, subject: task.subject, isDone: task.isDone) {
                                        withAnimation(.spring) { viewModel.toggle(task) }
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
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background { ThemedCanvasBackground() }
            .navigationTitle("Օրացույց")
            .navigationDestination(for: LessonRoute.self) { LessonDetailView(store: store, route: $0) }
            .toolbar {
                Button("Այսօր") {
                    withAnimation(.snappy) { viewModel.selectedDate = .now }
                }
                .fontWeight(.semibold)
            }
        }
    }
}
