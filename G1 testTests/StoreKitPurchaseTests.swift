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

/// OFF by default. Apple's local test store (SKTestSession) returns no
/// products and can't buy in automated runs on the iOS 26.5 simulator
/// (macOS 27), even though buying, refunding and the paywall work when the
/// app runs normally with G1Products.storekit (checked by hand, Dec 2026).
/// The purchase logic itself is covered by EntitlementStoreTests with a fake
/// store. To try these again: Edit Scheme > Test > Arguments >
/// Environment Variables, add RUN_STOREKIT_TESTS = 1.
/// Before release, also check purchase / restore / refund with a sandbox
/// Apple account on a real device.
private let storeKitTestsEnabled =
    ProcessInfo.processInfo.environment["RUN_STOREKIT_TESTS"] == "1"

@MainActor
@Suite("StoreKit purchases", .serialized,
       .enabled(if: storeKitTestsEnabled,
                "Set RUN_STOREKIT_TESTS=1; the local test store is unreliable on this simulator"))
struct StoreKitPurchaseTests {
    private let session: SKTestSession
    /// The real AppStore.sync() can ask for an Apple ID, so it is skipped.
    private let service = StoreKitPurchaseService(sync: {})

    /// Xcode doesn't always copy .storekit files into the test bundle (folders
    /// it keeps in sync treat them as configuration, not resources). Fall
    /// back to the copy next to this file; the Simulator can read it there.
    private static func configurationURL() -> URL? {
        if let bundled = Bundle(for: BundleToken.self)
            .url(forResource: "G1Products", withExtension: "storekit") {
            return bundled
        }
        let local = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("G1Products.storekit")
        return FileManager.default.fileExists(atPath: local.path) ? local : nil
    }

    init() throws {
        let url = try #require(Self.configurationURL(), "G1Products.storekit not found")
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
