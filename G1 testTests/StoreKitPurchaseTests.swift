//
//  StoreKitPurchaseTests.swift
//  G1 testTests
//
//  The real StoreKit code against Apple's local test store
//  (G1Products.storekit). No App Store account is involved.
//

import Foundation
import StoreKit
import StoreKitTest
import Testing
@testable import G1_test

private final class BundleToken {}

@MainActor
@Suite("StoreKit purchases", .serialized)
struct StoreKitPurchaseTests {
    private let session: SKTestSession
    /// The real AppStore.sync() can ask for an Apple ID, so it is skipped.
    private let service = StoreKitPurchaseService(sync: {})

    init() throws {
        let url = try #require(
            Bundle(for: BundleToken.self).url(forResource: "G1Products", withExtension: "storekit")
        )
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }

    private func makeStore() -> EntitlementStore {
        EntitlementStore(service: service,
                         ads: AdCoordinator(provider: PlaceholderAdProvider()),
                         defaults: nil)
    }

    @Test func productHasAPrice() async throws {
        let price = try await service.price()
        #expect(price.contains("4.99"))
    }

    @Test func purchaseRemovesAds() async throws {
        let store = makeStore()
        await store.start()
        #expect(store.showsAds)

        let result = await store.purchase()
        #expect(result == .purchased)
        #expect(!store.showsAds)
        let owned = await service.hasPremiumEntitlement()
        #expect(owned)
    }

    @Test func restoreFindsAnEarlierPurchase() async throws {
        // Bought outside this install, as after reinstalling the app.
        _ = try await session.buyProduct(identifier: PremiumProduct.id)
        let store = makeStore()
        let result = await store.restore()
        #expect(result == .restored)
        #expect(!store.showsAds)
    }

    @Test func refundBringsAdsBack() async throws {
        let transaction = try await session.buyProduct(identifier: PremiumProduct.id)
        let store = makeStore()
        await store.start()
        #expect(store.isPremium)

        try session.refundTransaction(identifier: UInt(transaction.id))
        let refunded = await eventually { !store.isPremium }
        #expect(refunded)
        #expect(store.showsAds)
    }
}
