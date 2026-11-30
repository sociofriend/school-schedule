import Foundation
import Observation
import OSLog
import StoreKit

/// Premium subscription state (StoreKit 2). StoreKit is the source of truth on device;
/// every verified transaction is also mirrored to `PaymentServer` for server-side checks.
@MainActor
@Observable
final class PremiumStore {
    static let productIDs = [
        "com.sociofriend.dasacucak.premium.monthly",
        "com.sociofriend.dasacucak.premium.yearly",
    ]

    private(set) var isPremium: Bool
    private(set) var expiresAt: Date?
    /// Ties App Store purchases to this install on the server (`appAccountToken`).
    let accountToken: UUID

    @ObservationIgnored private let client: PaymentClient?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var updates: Task<Void, Never>?
    private static let tokenKey = "premium.accountToken"
    /// Cached flag in the App Group, readable by the widget.
    static let activeKey = "premium.active"
    private let log = Logger(subsystem: "Dasacucak", category: "Premium")

    init(client: PaymentClient? = .live, defaults: UserDefaults = AppGroup.defaults) {
        self.client = client
        self.defaults = defaults
        if let stored = defaults.string(forKey: Self.tokenKey).flatMap(UUID.init(uuidString:)) {
            accountToken = stored
        } else {
            accountToken = UUID()
            defaults.set(accountToken.uuidString, forKey: Self.tokenKey)
        }
        isPremium = defaults.bool(forKey: Self.activeKey)
    }

    /// Listens for renewals, refunds and purchases made elsewhere, then syncs current entitlements.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    /// Recomputes `isPremium` and mirrors each active transaction to the server (on launch and foreground).
    func refresh() async {
        var active: Transaction?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            active = transaction
            await mirror(result.jwsRepresentation)
        }
        isPremium = active != nil
        expiresAt = active?.expirationDate
        defaults.set(isPremium, forKey: Self.activeKey)
    }

    /// Finishes a purchase made in `PremiumView`, then refreshes (which mirrors it to the server).
    func complete(_ result: Product.PurchaseResult) async {
        if case .success(.verified(let transaction)) = result { await transaction.finish() }
        await refresh()
    }

    /// "Restore purchases": forces an App Store sync, then refreshes.
    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }

    private func mirror(_ jws: String) async {
        guard let client else { return }
        do { try await client.sync(signedTransaction: jws) } catch { log.error("Payment sync failed: \(error)") }
    }
}
