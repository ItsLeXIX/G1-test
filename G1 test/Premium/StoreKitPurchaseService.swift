//
//  StoreKitPurchaseService.swift
//  G1 test
//
//  StoreKit 2. Only Apple-signed (`.verified`) transactions are accepted.
//

import Foundation
import StoreKit

@MainActor
final class StoreKitPurchaseService: PurchaseService {
    private let sync: @Sendable () async throws -> Void

    /// `sync` is replaceable because the real one may ask for an Apple ID.
    init(sync: @escaping @Sendable () async throws -> Void = { try await AppStore.sync() }) {
        self.sync = sync
    }

    func price() async throws -> String {
        try await product().displayPrice
    }

    func hasPremiumEntitlement() async -> Bool {
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == PremiumProduct.id,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    func purchase() async throws -> PurchaseOutcome {
        switch try await product().purchase() {
        case .success(.verified(let transaction)):
            await transaction.finish()
            return .purchased
        case .success(.unverified):
            throw PurchaseError.unverified
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    func restore() async throws {
        do {
            try await sync()
        } catch StoreKitError.userCancelled {
            throw PurchaseError.cancelled
        }
    }

    func entitlementChanges() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let listener = Task.detached {
                for await result in StoreKit.Transaction.updates {
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                    }
                    continuation.yield()
                }
            }
            continuation.onTermination = { _ in listener.cancel() }
        }
    }

    private func product() async throws -> Product {
        guard let product = try await Product.products(for: [PremiumProduct.id]).first else {
            throw PurchaseError.productUnavailable
        }
        return product
    }
}
