//
//  PurchaseService.swift
//  G1 test
//
//  What the app needs from a store. StoreKitPurchaseService is the real one;
//  FakePurchaseService stands in for tests and previews.
//

import Foundation

enum PremiumProduct {
    /// One-time, non-consumable "Remove Ads — Lifetime".
    static let id = "g1.premium.lifetime"
}

enum PurchaseOutcome: Equatable {
    case purchased
    case cancelled
    /// Waiting for approval (Ask to Buy, bank checks).
    case pending
}

enum PurchaseError: Error {
    case productUnavailable
    case unverified
    case cancelled
}

@MainActor
protocol PurchaseService {
    /// The localized price, as the store formats it.
    func price() async throws -> String
    /// Whether a verified, unrefunded purchase exists right now.
    func hasPremiumEntitlement() async -> Bool
    func purchase() async throws -> PurchaseOutcome
    /// Asks the store to re-sync this account's purchases.
    func restore() async throws
    /// Fires whenever purchases change: a refund, an approval, another device.
    func entitlementChanges() -> AsyncStream<Void>
}

@MainActor
final class FakePurchaseService: PurchaseService {
    var isOwned = false
    var purchaseResult: Result<PurchaseOutcome, PurchaseError> = .success(.purchased)
    /// Whether restoring turns up an earlier purchase.
    var restoreFindsPurchase = false
    var restoreError: PurchaseError?
    /// Makes the ownership check slow, like a store that hangs.
    var entitlementDelay: Duration?
    private var changes: AsyncStream<Void>.Continuation?

    func price() async throws -> String { "CA$4.99" }

    func hasPremiumEntitlement() async -> Bool {
        if let entitlementDelay { try? await Task.sleep(for: entitlementDelay) }
        return isOwned
    }

    func purchase() async throws -> PurchaseOutcome {
        let outcome = try purchaseResult.get()
        if outcome == .purchased { isOwned = true }
        return outcome
    }

    func restore() async throws {
        if let restoreError { throw restoreError }
        if restoreFindsPurchase { isOwned = true }
    }

    func entitlementChanges() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        changes = continuation
        return stream
    }

    /// Simulates Apple refunding the purchase.
    func refund() {
        isOwned = false
        changes?.yield()
    }
}
