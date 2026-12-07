//
//  AdCoordinatorTests.swift
//  G1 testTests
//
//  What actually reaches the ad network, checked with a fake provider.
//

import SwiftUI
import Testing
@testable import G1_test

@MainActor
private final class FakeAdProvider: AdProvider {
    enum Request: Equatable {
        case banner, native, interstitial, appOpen, rewarded
    }

    private(set) var requests: [Request] = []
    /// What the full-screen calls report back.
    var succeeds = true

    func banner(language: AppLanguage?) -> AnyView {
        requests.append(.banner)
        return AnyView(EmptyView())
    }

    func nativeAd(language: AppLanguage) -> AnyView {
        requests.append(.native)
        return AnyView(EmptyView())
    }

    func showInterstitial(language: AppLanguage?) async -> Bool {
        requests.append(.interstitial)
        return succeeds
    }

    func showAppOpen() async -> Bool {
        requests.append(.appOpen)
        return succeeds
    }

    func showRewarded(language: AppLanguage?) async -> Bool {
        requests.append(.rewarded)
        return succeeds
    }
}

@MainActor
@Suite("AdCoordinator")
struct AdCoordinatorTests {
    let clock = FakeClock()
    private let provider = FakeAdProvider()

    private func makeAds() -> AdCoordinator {
        AdCoordinator(provider: provider,
                      policy: AdPolicy(now: { [clock] in clock.now }))
    }

    /// Exercises every way a screen can ask for an ad.
    private func askForEverything(_ ads: AdCoordinator) async {
        _ = ads.banner(language: .english)
        _ = ads.nativeAd(language: .english)
        await ads.appDidLaunch()
        await ads.showInterstitialIfDue(.quizStart, language: .english)
        await ads.showInterstitialIfDue(.quizFinish, language: .english)
        ads.appDidEnterBackground()
        clock.advance(minutes: 5 * 60)
        await ads.appDidBecomeActive()
        await ads.watchRewardedAd(language: .english)
    }

    @Test func premiumUsersMakeNoAdRequestsAtAll() async {
        let ads = makeAds()
        ads.setPremium(true)
        await askForEverything(ads)
        #expect(provider.requests.isEmpty)
        #expect(!ads.showsAds)
    }

    @Test func rewardedAdFreeUsersMakeNoFurtherRequests() async {
        let ads = makeAds()
        await ads.watchRewardedAd(language: .english)
        #expect(provider.requests == [.rewarded])

        _ = ads.banner(language: .english)
        await ads.showInterstitialIfDue(.quizStart, language: .english)
        await ads.watchRewardedAd(language: .english)
        #expect(provider.requests == [.rewarded])
    }

    @Test func abandonedRewardedAdGrantsNothing() async {
        let ads = makeAds()
        provider.succeeds = false
        await ads.watchRewardedAd(language: .english)
        #expect(ads.showsAds)
    }

    @Test func appOpenShowsOnceOnColdStart() async {
        let ads = makeAds()
        await ads.appDidLaunch()
        await ads.appDidLaunch()
        #expect(provider.requests == [.appOpen])
    }

    @Test func appOpenShowsAgainOnlyAfterALongAbsence() async {
        let ads = makeAds()
        ads.appDidEnterBackground()
        clock.advance(minutes: 10)
        await ads.appDidBecomeActive()
        #expect(provider.requests.isEmpty)

        ads.appDidEnterBackground()
        clock.advance(minutes: 4 * 60)
        await ads.appDidBecomeActive()
        #expect(provider.requests == [.appOpen])
    }

    @Test func interstitialsRespectTheGap() async {
        let ads = makeAds()
        await ads.showInterstitialIfDue(.quizStart, language: .english)
        await ads.showInterstitialIfDue(.quizFinish, language: .english)
        #expect(provider.requests == [.interstitial])

        clock.advance(seconds: 90)
        await ads.showInterstitialIfDue(.quizFinish, language: .english)
        #expect(provider.requests == [.interstitial, .interstitial])
    }

    @Test func anInterstitialThatFailsToShowDoesNotStartTheGap() async {
        let ads = makeAds()
        provider.succeeds = false
        await ads.showInterstitialIfDue(.quizStart, language: .english)
        await ads.showInterstitialIfDue(.quizStart, language: .english)
        #expect(provider.requests == [.interstitial, .interstitial])
    }

    @Test func upsellBecomesDueAfterThreeInterstitials() async {
        let ads = makeAds()
        for shown in 1...3 {
            #expect(!ads.isUpsellDue)
            await ads.showInterstitialIfDue(.quizStart, language: .english)
            clock.advance(seconds: 90)
            #expect(provider.requests.count == shown)
        }
        #expect(ads.isUpsellDue)
        ads.dismissUpsell()
        #expect(!ads.isUpsellDue)
    }
}
