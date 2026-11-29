import SwiftUI

/// Compact hero banner: live countdown during school hours, or a cheerful day summary outside school.
struct NowCard: View {
    let phase: DayPhase?
    let lessons: [LessonSlot]
    let lessonsDone: Int
    let isToday: Bool
    let dayLabel: String
    @Environment(\.theme) private var theme
    @Environment(\.schoolGrade) private var schoolGrade

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
            if showsDayProgress { beads }
        }
        .foregroundStyle(ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay {
                    ZStack {
                        Circle()
                            .fill(.white.opacity(0.14))
                            .frame(width: 120, height: 120)
                            .offset(x: 135, y: -45)
                        Circle()
                            .fill(.white.opacity(0.08))
                            .frame(width: 74, height: 74)
                            .offset(x: -115, y: 55)
                    }
                }
                .clipShape(.rect(cornerRadius: 22, style: .continuous))
        }
        .shadow(color: tint.opacity(0.28), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case let .inLesson(lesson, next):
            liveRow(lesson, badge: "Հիմա") {
                if let start = lesson.start, let end = lesson.end {
                    ProgressView(timerInterval: start...end, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        HStack(spacing: 4) {
                            Text("Ավարտին՝")
                            Text(timerInterval: Date.now...max(end, .now), countsDown: true).monospacedDigit()
                        }
                    }
                    .tint(.white)
                }
                if let next { Text("Հետո՝ \(next.subject)").font(.subheadline.weight(.semibold)).opacity(0.9) }
            }
        case let .onBreak(next):
            liveRow(next, badge: "Դասամիջոց 🍎") { countdown(to: next.start, prefix: "Կսկսվի") }
        case let .beforeSchool(first):
            liveRow(first, badge: "Առաջին դասը") { countdown(to: first.start, prefix: "Մինչև դասը") }
        case .finished, nil:
            compactDaySummary
        }
    }

    private var compactDaySummary: some View {
        HStack(spacing: 14) {
            Text(lessons.isEmpty ? "🎉" : (isToday ? "🏆" : "🚀"))
                .font(.system(size: 34))
                .frame(width: 52, height: 52)
                .background(.white.opacity(0.18), in: .rect(cornerRadius: 16, style: .continuous))
                .ambient(.bob)

            VStack(alignment: .leading, spacing: 4) {
                if lessons.isEmpty {
                    Text("Ազատ օր է").font(.headline.bold())
                    Text("Դասեր չկան, լիցքավորվիր").font(.subheadline).opacity(0.9)
                } else {
                    Text(isToday ? "Այսօրվա դասերն ավարտվեցին" : dayLabel)
                        .font(.headline.bold())
                        .lineLimit(1)
                    HStack(spacing: 10) {
                        Label("\(lessons.count) դաս", systemImage: "book.closed.fill")
                        if let timeSpan {
                            Label(timeSpan, systemImage: "clock.fill")
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .opacity(0.92)
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// Groups contiguous lesson periods into exact time ranges (e.g. "08:15–12:45, 13:40–15:15" when there's a free period, or "08:15–14:25" when continuous).
    private var timeSpan: String? {
        let sorted = lessons.sorted { $0.period < $1.period }
        guard !sorted.isEmpty else { return nil }
        var blocks: [(first: LessonSlot, last: LessonSlot)] = []
        for slot in sorted {
            if let lastBlock = blocks.last, slot.period == lastBlock.last.period + 1 {
                blocks[blocks.count - 1].last = slot
            } else {
                blocks.append((slot, slot))
            }
        }
        let ranges = blocks.compactMap { block -> String? in
            guard let start = block.first.start else { return nil }
            let end = block.last.end ?? block.last.start ?? start
            return "\(start.armenianTime())–\(end.armenianTime())"
        }
        return ranges.isEmpty ? nil : ranges.joined(separator: ", ")
    }

    private func liveRow(_ lesson: LessonSlot, badge: String, @ViewBuilder detail: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: SubjectStyle(subject: lesson.subject, grade: schoolGrade ?? SubjectStyle.savedGrade).symbol)
                .font(.system(size: 26, weight: .bold))
                .frame(width: 54, height: 54)
                .themedIdle()
                .ambient(.bob)
                .background(.white.opacity(0.22), in: .rect(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                EmojiText(badge)
                    .font(.caption.weight(.heavy))
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(.white.opacity(0.24), in: .capsule)
                Text(lesson.subject).font(.title3.bold()).lineLimit(2).minimumScaleFactor(0.85)
                HStack(spacing: 10) {
                    if let start = lesson.start { Label(start.armenianTime(), systemImage: "clock") }
                    if !lesson.room.isEmpty { Label(lesson.room, systemImage: "door.left.hand.open") }
                }
                .font(.caption.weight(.semibold)).opacity(0.92)
                detail()
            }
        }
    }

    @ViewBuilder private func countdown(to date: Date?, prefix: String) -> some View {
        if let date, date > .now {
            HStack(spacing: 4) {
                Text("\(prefix)՝")
                Text(timerInterval: Date.now...date, countsDown: true).monospacedDigit()
            }
            .font(.subheadline.weight(.bold))
        }
    }

    /// Only show day progress during today's school hours.
    private var showsDayProgress: Bool {
        guard isToday, !lessons.isEmpty else { return false }
        switch phase {
        case .inLesson, .onBreak: return true
        case .finished: return lessonsDone > 0
        case .beforeSchool, nil: return false
        }
    }

    private var beads: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Անցած դասեր՝ \(lessonsDone)/\(lessons.count)")
                .font(.caption.weight(.semibold))
                .opacity(0.88)
            HStack(spacing: 6) {
                ForEach(Array(lessons.enumerated()), id: \.element.id) { index, _ in
                    Capsule()
                        .fill(Color.white.opacity(index < lessonsDone ? 1 : 0.3))
                        .frame(height: 7)
                }
            }
            .animation(.spring, value: lessonsDone)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Անցած դասեր՝ \(lessonsDone)՝ \(lessons.count)-ից")
    }

    private var ink: Color {
        switch phase {
        case .inLesson, .onBreak, .beforeSchool: .white
        case .finished, nil: theme.onAccent
        }
    }

    private var tint: Color {
        switch phase {
        case let .inLesson(lesson, _): SubjectStyle(subject: lesson.subject).color
        case let .onBreak(next): SubjectStyle(subject: next.subject).color
        case let .beforeSchool(first): SubjectStyle(subject: first.subject).color
        case .finished, nil: theme.accent
        }
    }

    private var gradientColors: [Color] {
        switch phase {
        case .inLesson, .onBreak, .beforeSchool:
            [tint, tint.opacity(0.78)]
        case .finished, nil:
            theme.heroGradient
        }
    }
}
