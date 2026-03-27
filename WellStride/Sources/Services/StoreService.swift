import StoreKit
import SwiftUI

@MainActor
final class StoreService: ObservableObject {
    @Published var isPremium = false
    @Published var product: Product?
    @Published var purchaseState: PurchaseState = .idle

    enum PurchaseState: Equatable {
        case idle
        case purchasing
        case purchased
        case failed(String)
        case restored
    }

    nonisolated static let premiumProductID = "com.cowboystateops.wellstride.premium"
    private static let premiumKey = "isPremiumUnlocked"

    // Free tier limits
    static let freeWorkoutsPerWeek = 3

    init() {
        // Check cached purchase state
        isPremium = UserDefaults.standard.bool(forKey: Self.premiumKey)

        Task {
            await loadProduct()
            await checkExistingPurchases()
            listenForTransactions()
        }
    }

    // MARK: - Load Product

    private func loadProduct() async {
        do {
            let products = try await Product.products(for: [Self.premiumProductID])
            product = products.first
        } catch {
            #if DEBUG
            print("Failed to load products: \(error)")
            #endif
        }
    }

    // MARK: - Purchase

    func purchase() async {
        guard let product else {
            purchaseState = .failed("Product not available")
            return
        }

        purchaseState = .purchasing

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                unlockPremium()
                purchaseState = .purchased

            case .userCancelled:
                purchaseState = .idle

            case .pending:
                purchaseState = .idle

            @unknown default:
                purchaseState = .idle
            }
        } catch {
            purchaseState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Restore

    func restore() async {
        purchaseState = .purchasing

        do {
            try await AppStore.sync()
            await checkExistingPurchases()

            if isPremium {
                purchaseState = .restored
            } else {
                purchaseState = .failed("No previous purchase found")
            }
        } catch {
            purchaseState = .failed("Restore failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Check Existing Purchases

    private func checkExistingPurchases() async {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if transaction.productID == Self.premiumProductID {
                    unlockPremium()
                    return
                }
            }
        }
    }

    // MARK: - Listen for Transactions

    private func listenForTransactions() {
        Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    if transaction.productID == StoreService.premiumProductID {
                        await transaction.finish()
                        self?.unlockPremium()
                    }
                }
            }
        }
    }

    // MARK: - Verification

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }

    // MARK: - Unlock

    private func unlockPremium() {
        isPremium = true
        UserDefaults.standard.set(true, forKey: Self.premiumKey)
    }

    // MARK: - Free Tier Check

    func canDoFreeWorkout(completedThisWeek: Int) -> Bool {
        if isPremium { return true }
        return completedThisWeek < Self.freeWorkoutsPerWeek
    }
}
