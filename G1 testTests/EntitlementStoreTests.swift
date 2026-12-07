//
//  EntitlementStoreTests.swift
//  G1 testTests
//
//  Premium logic against a fake store, plus the saved ad-free hour.
//

import Foundation
import SwiftUI
import Testing
@testable import G1_test

/// Waits for work that happens on another task.
@MainActor
func eventually(_ condition: () async -> Bool) async -> Bool {
    for _ in 0..<200 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(25))
    }
    return false
}

private func throwawayDefaults() -> UserDefaults {
    let suite = "G1Tests-\(UUID().uuidString)"
    return UserDefaults(suiteName: suite)!
}

@MainActor
@Suite("EntitlementStore")
struct EntitlementStoreTests {
    private let service = FakePurchaseService()
    private let ads = AdCoordinator(provider: PlaceholderAdProvider())

    private func makeStore(_ defaults: UserDefaults? = nil) -> EntitlementStore {
        EntitlementStore(service: service, ads: ads, defaults: defaults)
    }

    @Test func noAdsAreAllowedUntilOwnershipIsChecked() async {
        let store = makeStore()
        #expect(!store.showsAds)
        await store.start()
        #expect(!store.isPremium)
        #expect(store.showsAds)
    }

    @Test func aHangingStoreDoesNotSwitchAdsOff() async {
        service.entitlementDelay = .seconds(60)
        let store = makeStore()
        let answered = await store.start(timeout: .milliseconds(50))
        #expect(!answered)
        #expect(store.showsAds)
    }

    @Test func aLateAnswerStillRemovesAds() async {
        service.isOwned = true
        service.entitlementDelay = .milliseconds(300)
        let store = makeStore()
        let answered = await store.start(timeout: .milliseconds(20))
        #expect(!answered)

        let removed = await eventually { store.isPremium }
        #expect(removed)
        #expect(!store.showsAds)
    }

    @Test func aPromptAnswerIsReported() async {
        let answered = await makeStore().start()
        #expect(answered)
    }

    @Test func buyingRemovesAds() async {
        let store = makeStore()
        await store.start()
        let result = await store.purchase()
        #expect(result == .purchased)
        #expect(store.isPremium)
        #expect(!store.showsAds)
    }

    @Test func cancelledPendingAndFailedPurchasesKeepAds() async {
        let store = makeStore()
        await store.start()

        service.purchaseResult = .success(.cancelled)
        let cancelled = await store.purchase()
        service.purchaseResult = .success(.pending)
        let pending = await store.purchase()
        service.purchaseResult = .failure(.unverified)
        let failed = await store.purchase()

        #expect(cancelled == .cancelled)
        #expect(pending == .pending)
        #expect(failed == .failed)
        #expect(!store.isPremium)
        #expect(store.showsAds)
    }

    @Test func restoreBringsBackAnEarlierPurchase() async {
        let store = makeStore()
        await store.start()
        service.restoreFindsPurchase = true
        let result = await store.restore()
        #expect(result == .restored)
        #expect(!store.showsAds)
    }

    @Test func restoreReportsWhenThereIsNothing() async {
        let store = makeStore()
        let result = await store.restore()
        #expect(result == .nothingToRestore)
    }

    @Test func restoreReportsCancellationAndFailure() async {
        let store = makeStore()
        service.restoreError = .cancelled
        let cancelled = await store.restore()
        service.restoreError = .productUnavailable
        let failed = await store.restore()
        #expect(cancelled == .cancelled)
        #expect(failed == .failed)
    }

    @Test func aRefundBringsAdsBack() async {
        service.isOwned = true
        let store = makeStore()
        await store.start()
        #expect(store.isPremium)

        service.refund()
        let refunded = await eventually { !store.isPremium }
        #expect(refunded)
        #expect(store.showsAds)
    }

    @Test func theCachedFlagAppliesImmediately() {
        let defaults = throwawayDefaults()
        defaults.set(true, forKey: EntitlementStore.cacheKey)
        let store = makeStore(defaults)
        #expect(store.isPremium)
        #expect(!store.showsAds)
    }

    @Test func aWrongCachedFlagIsCorrected() async {
        let defaults = throwawayDefaults()
        defaults.set(true, forKey: EntitlementStore.cacheKey)
        let store = makeStore(defaults)
        await store.start()
        #expect(!store.isPremium)
        #expect(store.showsAds)
        #expect(!defaults.bool(forKey: EntitlementStore.cacheKey))
    }

    @Test func loadsThePrice() async {
        let store = makeStore()
        await store.loadPrice()
        #expect(store.price == "CA$4.99")
    }
}

@MainActor
@Suite("Rewarded ad-free time")
struct AdFreeTimeTests {
    let clock = FakeClock()
    let defaults = throwawayDefaults()

    private func makeAds() -> AdCoordinator {
        AdCoordinator(provider: SilentAdProvider(),
                      policy: AdPolicy(now: { [clock] in clock.now }),
                      defaults: defaults)
    }

    @Test func survivesRelaunch() async {
        await makeAds().watchRewardedAd(language: .english)
        clock.advance(minutes: 30)
        let relaunched = makeAds()
        #expect(relaunched.isTemporarilyAdFree)
        #expect(!relaunched.showsAds)
    }

    @Test func expires() async {
        let ads = makeAds()
        await ads.watchRewardedAd(language: .english)
        clock.advance(minutes: 60)
        ads.refreshAdFree()
        #expect(!ads.isTemporarilyAdFree)
        #expect(ads.showsAds)
        #expect(defaults.object(forKey: AdCoordinator.adFreeKey) as? Date == nil)
    }

    @Test func aTamperedDateCannotExceedOneReward() {
        defaults.set(clock.now.addingTimeInterval(365 * 24 * 3600), forKey: AdCoordinator.adFreeKey)
        let ads = makeAds()
        clock.advance(minutes: 60)
        #expect(!ads.isTemporarilyAdFree)
    }

    @Test func relaunchingDoesNotRenewACappedReward() {
        defaults.set(clock.now.addingTimeInterval(24 * 3600), forKey: AdCoordinator.adFreeKey)
        _ = makeAds()
        clock.advance(minutes: 30)
        _ = makeAds()
        clock.advance(minutes: 30)
        #expect(!makeAds().isTemporarilyAdFree)
    }

    @Test func turningTheClockBackWhileOpenIsCapped() async {
        let ads = makeAds()
        await ads.watchRewardedAd(language: .english)
        clock.advance(minutes: -24 * 60)
        ads.refreshAdFree()
        clock.advance(minutes: 60)
        #expect(!ads.isTemporarilyAdFree)
    }
}

/// Every full-screen ad "plays" instantly and successfully.
@MainActor
private final class SilentAdProvider: AdProvider {
    func banner(language: AppLanguage?) -> AnyView { AnyView(EmptyView()) }
    func nativeAd(language: AppLanguage) -> AnyView { AnyView(EmptyView()) }
    func showInterstitial(language: AppLanguage?) async -> Bool { true }
    func showAppOpen() async -> Bool { true }
    func showRewarded(language: AppLanguage?) async -> Bool { true }
}
