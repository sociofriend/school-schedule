import SwiftUI

struct RootView: View {
    let environment: AppEnvironment
    @State private var today: TodayViewModel
    @State private var calendar: CalendarViewModel
    @State private var tasks: TasksViewModel
    @State private var notes: NotesViewModel
    @State private var settings: SettingsViewModel
    @State private var profile: ProfileViewModel
    @State private var inbox: ShareInboxViewModel
    @State private var tab: AppTab = .today
    @Environment(\.scenePhase) private var scenePhase

    init(environment: AppEnvironment) {
        self.environment = environment
        let store = environment.store
        _today = State(initialValue: TodayViewModel(store: store, backpack: BackpackViewModel()))
        _calendar = State(initialValue: CalendarViewModel(store: store))
        _tasks = State(initialValue: TasksViewModel(store: store))
        _notes = State(initialValue: NotesViewModel(store: store))
        _profile = State(initialValue: ProfileViewModel())
        _inbox = State(initialValue: ShareInboxViewModel(store: store))
        _settings = State(initialValue: SettingsViewModel(store: store, notifications: environment.notifications))
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                tabPage(.today) {
                    TodayView(
                        viewModel: today,
                        tasks: tasks,
                        notes: notes,
                        profile: profile,
                        store: environment.store,
                        onOpenTasks: { withAnimation { tab = .tasks } }
                    )
                }
                tabPage(.calendar) {
                    CalendarScreen(viewModel: calendar, store: environment.store, sender: profile.name, grade: profile.grade)
                }
                tabPage(.tasks) {
                    StudyHubView(tasks: tasks, notes: notes, store: environment.store, sender: profile.name, grade: profile.grade)
                }
                tabPage(.settings) {
                    SettingsView(viewModel: settings, profile: profile, store: environment.store, premium: environment.premium)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Docked cleanly below the content stack so it never overlaps lists, forms, or buttons.
            ThemedTabBar(selection: $tab, badges: [.tasks: tasks.dueSoonCount])
        }
        .themed(profile.isComplete ? profile.theme : nil, appearance: profile.appearance)
        .environment(\.schoolGrade, profile.grade)
        .fullScreenCover(isPresented: .constant(!profile.isComplete)) {
            OnboardingView(profile: profile) { tab = .calendar }
        }
        // A share opened before onboarding waits until the profile is done.
        .sheet(item: Binding(get: { profile.isComplete ? inbox.package : nil }, set: { if $0 == nil { inbox.decline() } })) {
            ShareInboxView(viewModel: inbox, package: $0)
        }
        .alert("Չհաջողվեց բացել ֆայլը", isPresented: $inbox.failed) {
            Button("Լավ", role: .cancel) {}
        } message: {
            Text("Գուցե այն ստեղծվել է հավելվածի ավելի նոր տարբերակով։")
        }
        .overlay(alignment: .top) {
            if let banner = inbox.importedBanner {
                Text(banner)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.green.gradient, in: .capsule)
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: inbox.importedBanner)
        .onOpenURL { inbox.open($0) }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            today.reload()
            environment.notifications.rescheduleInBackground()
            Task { await environment.premium.refresh() }
        }
    }

    @ViewBuilder
    private func tabPage<Content: View>(_ target: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let isActive = tab == target
        content()
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
    }
}
