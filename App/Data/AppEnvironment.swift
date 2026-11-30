import Combine
import SwiftData
import WidgetKit

/// Composition root: builds shared services once.
@MainActor
final class AppEnvironment {
    let store: DataStore
    let notifications: NotificationScheduler
    let premium: PremiumStore
    private var cancellables = Set<AnyCancellable>()

    init(container: ModelContainer = SharedModelContainer.shared) {
        store = DataStore(container: container)
        store.seedSchedulesIfNeeded()
        store.seedDefaultPeriodsIfNeeded()
        notifications = NotificationScheduler(store: store)
        notifications.start()
        premium = PremiumStore()
        premium.start()

        store.changes
            .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main)
            .sink { WidgetCenter.shared.reloadAllTimelines() }
            .store(in: &cancellables)
    }
}
