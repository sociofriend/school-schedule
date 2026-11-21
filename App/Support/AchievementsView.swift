import SwiftUI

/// Computed XP, level, title, and unlockable badges from the student's real activity in the app.
struct StudentStats {
    struct Badge: Identifiable {
        let id: String
        let emoji: String
        let title: String
        let requirement: String
        let unlocked: Bool
        let tint: Color
    }

    let totalDoneTasks: Int
    let starsThisWeek: Int
    let streak: Int
    let notesCount: Int
    let mediaCount: Int
    let backpackPacked: Bool

    var xp: Int {
        totalDoneTasks * 10
            + streak * 15
            + notesCount * 5
            + mediaCount * 5
            + (backpackPacked ? 10 : 0)
    }

    var level: Int { max(1, xp / 100 + 1) }
    var xpIntoLevel: Int { xp % 100 }
    var levelProgress: Double { Double(xpIntoLevel) / 100.0 }
    var xpToNextLevel: Int { 100 - xpIntoLevel }

    var rankTitle: String {
        switch level {
        case 1: "Սկսնակ"
        case 2: "Հետազոտող"
        case 3: "Գերազանցիկ"
        case 4: "Դասարանի աստղ"
        case 5: "Գիտելիքի չեմպիոն"
        default: "Դպրոցի լեգենդ"
        }
    }

    var rankEmoji: String {
        switch level {
        case 1: "🌱"
        case 2: "📖"
        case 3: "⚡️"
        case 4: "🚀"
        case 5: "👑"
        default: "🏆"
        }
    }

    var badges: [Badge] {
        [
            Badge(id: "streak3", emoji: "🔥", title: "3 օր անընդմեջ", requirement: "3 օր շարունակ արված անելիք", unlocked: streak >= 3, tint: .orange),
            Badge(id: "streak7", emoji: "🌋", title: "Շաբաթվա կրակ", requirement: "7 օր անընդմեջ", unlocked: streak >= 7, tint: .red),
            Badge(id: "tasks10", emoji: "⭐️", title: "10 անելիք", requirement: "Ավարտիր 10 տնային", unlocked: totalDoneTasks >= 10, tint: .yellow),
            Badge(id: "tasks50", emoji: "🏆", title: "50 անելիք", requirement: "Ավարտիր 50 տնային", unlocked: totalDoneTasks >= 50, tint: .purple),
            Badge(id: "week5", emoji: "💎", title: "Շաբաթվա աստղ", requirement: "5+ աստղ այս շաբաթ", unlocked: starsThisWeek >= 5, tint: .cyan),
            Badge(id: "notes5", emoji: "✏️", title: "Գրառող", requirement: "5+ դասի գրառում", unlocked: notesCount >= 5, tint: .blue),
            Badge(id: "media5", emoji: "📸", title: "Լուսանկարիչ", requirement: "5+ նկար կամ ֆայլ", unlocked: mediaCount >= 5, tint: .teal),
            Badge(id: "backpack", emoji: "🎒", title: "Միշտ պատրաստ", requirement: "Հավաքիր պայուսակդ", unlocked: backpackPacked, tint: .green),
        ]
    }

    var unlockedCount: Int { badges.filter(\.unlocked).count }

    /// Short, fun comparison card text classmates can paste/send in their class chat.
    func shareSummary(name: String, grade: Int?) -> String {
        let headerName = name.isEmpty ? "Իմ արդյունքները" : name
        let gradeText = grade.map { " · \(ArmenianCurriculum.gradeName($0))" } ?? ""
        return """
        \(rankEmoji) \(headerName)\(gradeText)
        Մակարդակ \(level) — \(rankTitle) (\(xp) XP)
        🔥 \(streak) օր անընդմեջ · ⭐️ \(starsThisWeek) աստղ այս շաբաթ
        ✅ \(totalDoneTasks) արված անելիք · 🏅 \(unlockedCount)/\(badges.count) մրցանակ
        Իսկ քո մակարդակը ո՞րն է 👀 (#Դասացուցակ)
        """
    }

    @MainActor
    static func load(from store: DataStore, backpackComplete: Bool) -> StudentStats {
        let allTasks = store.tasks()
        let doneDates = allTasks.compactMap(\.completedAt)
        let streak = HomeworkStreak.days(tasks: allTasks.map { ($0.dueDate, $0.isDone) }, today: .now, calendar: store.calendar)
        let weekStart = store.calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .distantPast
        let starsThisWeek = doneDates.filter { $0 >= weekStart }.count
        return StudentStats(
            totalDoneTasks: allTasks.filter(\.isDone).count,
            starsThisWeek: starsThisWeek,
            streak: streak,
            notesCount: store.allNotes().count,
            mediaCount: store.allAttachments().count,
            backpackPacked: backpackComplete
        )
    }
}

/// Interactive achievements, level & classmate-comparison sheet.
struct AchievementsSheet: View {
    let stats: StudentStats
    let name: String
    let grade: Int?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    private let badgeColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    levelHeroCard
                    statsGrid
                    badgesSection
                    shareCardButton
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
            }
            .background { ThemedCanvasBackground() }
            .navigationTitle("Իմ նվաճումները")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Փակել") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }

    private var levelHeroCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Text(stats.rankEmoji)
                    .font(.system(size: 44))
                    .frame(width: 68, height: 68)
                    .background(.white.opacity(0.22), in: .circle)
                VStack(alignment: .leading, spacing: 4) {
                    Text("ՄԱԿԱՐԴԱԿ \(stats.level)")
                        .font(.caption.weight(.heavy))
                        .opacity(0.88)
                    Text(stats.rankTitle)
                        .font(.title2.bold())
                    Text("\(stats.xp) XP ընդհանուր")
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.92)
                }
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.25))
                        Capsule()
                            .fill(.white)
                            .frame(width: max(8, geo.size.width * stats.levelProgress))
                    }
                }
                .frame(height: 10)

                HStack {
                    Text("\(stats.xpIntoLevel)/100 XP")
                    Spacer()
                    Text("Հաջորդ մակարդակին՝ \(stats.xpToNextLevel) XP")
                }
                .font(.caption2.weight(.semibold))
                .opacity(0.9)
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(red: 0.42, green: 0.28, blue: 0.92), Color(red: 0.88, green: 0.30, blue: 0.56)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: .rect(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: Color.purple.opacity(0.28), radius: 12, y: 6)
    }

    private var statsGrid: some View {
        HStack(spacing: 10) {
            miniStat(emoji: "🔥", value: "\(stats.streak)", label: "Օր անընդմեջ", tint: .orange)
            miniStat(emoji: "⭐️", value: "\(stats.starsThisWeek)", label: "Այս շաբաթ", tint: .yellow)
            miniStat(emoji: "✅", value: "\(stats.totalDoneTasks)", label: "Արված", tint: .green)
            miniStat(emoji: "🏅", value: "\(stats.unlockedCount)/\(stats.badges.count)", label: "Մրցանակ", tint: .purple)
        }
    }

    private func miniStat(emoji: String, value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(emoji).font(.title3)
            Text(value)
                .font(.headline.bold())
                .monospacedDigit()
                .foregroundStyle(.primary)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(theme.surface, in: .rect(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }

    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Մրցանակներ")
                    .font(.title3.bold())
                Spacer()
                Text("\(stats.unlockedCount) / \(stats.badges.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: badgeColumns, spacing: 12) {
                ForEach(stats.badges) { badge in
                    VStack(spacing: 6) {
                        Text(badge.emoji)
                            .font(.system(size: 32))
                            .grayscale(badge.unlocked ? 0 : 1)
                            .opacity(badge.unlocked ? 1 : 0.45)
                        Text(badge.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(badge.unlocked ? .primary : .secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text(badge.requirement)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: 112)
                    .background(
                        badge.unlocked ? badge.tint.opacity(0.12) : theme.surface,
                        in: .rect(cornerRadius: 18, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(badge.unlocked ? badge.tint.opacity(0.45) : Color.secondary.opacity(0.15), lineWidth: badge.unlocked ? 1.5 : 1)
                    )
                }
            }
        }
    }

    private var shareCardButton: some View {
        let text = stats.shareSummary(name: name, grade: grade)
        return ShareLink(item: text) {
            Label("Կիսվել դասընկերների հետ և համեմատել", systemImage: "square.and.arrow.up")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(theme.accent.gradient, in: .rect(cornerRadius: 16, style: .continuous))
                .foregroundStyle(theme.onAccent)
        }
        .buttonStyle(BouncyButtonStyle())
        .padding(.top, 4)
    }
}
