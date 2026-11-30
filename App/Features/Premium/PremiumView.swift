import StoreKit
import SwiftUI

/// Premium paywall: Apple's native subscription store, tied to this install's `appAccountToken`.
struct PremiumView: View {
    let premium: PremiumStore
    @State private var isManaging = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if premium.isPremium {
                    active
                } else {
                    SubscriptionStoreView(productIDs: PremiumStore.productIDs) { header }
                        .storeButton(.visible, for: .restorePurchases)
                        .inAppPurchaseOptions { _ in [.appAccountToken(premium.accountToken)] }
                        .onInAppPurchaseCompletion { _, result in
                            guard case .success(let purchase) = result else { return }
                            await premium.complete(purchase)
                            if premium.isPremium { dismiss() }
                        }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Փակել") { dismiss() }
                }
            }
        }
        .manageSubscriptionsSheet(isPresented: $isManaging)
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "crown.fill")
                .font(.system(size: 54))
                .foregroundStyle(.yellow.gradient)
                .accessibilityHidden(true)
            Text("Դասացուցակ Պրեմիում").font(.title.bold())
            Text("Աջակցիր հավելվածին և ստացիր բոլոր նոր հնարավորությունները։")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    private var active: some View {
        VStack(spacing: 16) {
            header
            if let date = premium.expiresAt {
                Text("Ակտիվ է մինչև \(date.formatted(.dateTime.day().month(.wide).year().locale(.armenian)))")
                    .font(.headline)
            }
            Button("Կառավարել բաժանորդագրությունը") { isManaging = true }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
