//
//  AdPolicyTests.swift
//  G1 testTests
//
//  Ad rules, driven by a fake clock.
//

import Foundation
import Testing
@testable import G1_test

/// A clock the tests move by hand.
final class FakeClock {
    var now = Date(timeIntervalSinceReferenceDate: 0)

    func advance(seconds: TimeInterval) { now += seconds }
    func advance(minutes: TimeInterval) { advance(seconds: minutes * 60) }
    func advance(hours: TimeInterval) { advance(minutes: hours * 60) }
}

@Suite("AdConfig")
struct AdConfigTests {

    @Test func defaults() {
        let config = AdConfig()
        #expect(config.interstitialMinGapSeconds == 90)
        #expect(config.appOpenMinGapHours == 4)
        #expect(config.upsellEveryNInterstitials == 3)
        #expect(!config.halftimeInterstitialEnabled)
        #expect(config.rewardedAdFreeMinutes == 60)
    }

    @Test func tooSmallValuesAreRaised() {
        let config = AdConfig(interstitialMinGapSeconds: 0, appOpenMinGapHours: -5,
                              upsellEveryNInterstitials: 0, rewardedAdFreeMinutes: 0)
        #expect(config.interstitialMinGapSeconds == AdConfig.interstitialMinGapRange.lowerBound)
        #expect(config.appOpenMinGapHours == AdConfig.appOpenMinGapRange.lowerBound)
        #expect(config.upsellEveryNInterstitials == AdConfig.upsellEveryRange.lowerBound)
        #expect(config.rewardedAdFreeMinutes == AdConfig.rewardedAdFreeRange.lowerBound)
    }

    @Test func tooLargeValuesAreLowered() {
        let config = AdConfig(interstitialMinGapSeconds: .max, appOpenMinGapHours: .max,
                              upsellEveryNInterstitials: .max, rewardedAdFreeMinutes: .max)
        #expect(config.interstitialMinGapSeconds == AdConfig.interstitialMinGapRange.upperBound)
        #expect(config.appOpenMinGapHours == AdConfig.appOpenMinGapRange.upperBound)
        #expect(config.upsellEveryNInterstitials == AdConfig.upsellEveryRange.upperBound)
        #expect(config.rewardedAdFreeMinutes == AdConfig.rewardedAdFreeRange.upperBound)
    }
}

@Suite("AdPolicy")
struct AdPolicyTests {
    let clock = FakeClock()

    private func makePolicy(_ config: AdConfig = AdConfig()) -> AdPolicy {
        AdPolicy(config: config, now: { [clock] in clock.now })
    }

    // MARK: Eligibility

    @Test func freeUsersSeeAds() {
        #expect(makePolicy().adsAllowed)
    }

    @Test func premiumBlocksEverything() {
        var policy = makePolicy(AdConfig(halftimeInterstitialEnabled: true))
        policy.isPremium = true
        #expect(!policy.adsAllowed)
        #expect(!policy.canShowInterstitial(.quizStart))
        #expect(!policy.canShowInterstitial(.quizFinish))
        #expect(!policy.canShowInterstitial(.halftime))
        policy.recordEnteredBackground()
        clock.advance(hours: 10)
        let shows1 = policy.consumeReturnFromBackground()
        #expect(!shows1)
    }

    @Test func noRequestsWithoutConsent() {
        var policy = makePolicy()
        policy.canRequestAds = false
        #expect(!policy.adsAllowed)
        #expect(!policy.canShowInterstitial(.quizStart))
    }

    @Test func rewardedAdFreeTimeExpires() {
        var policy = makePolicy()
        policy.grantRewardedAdFree()
        #expect(policy.isTemporarilyAdFree)
        #expect(!policy.adsAllowed)

        clock.advance(minutes: 59)
        #expect(!policy.adsAllowed)

        clock.advance(minutes: 1)
        #expect(!policy.isTemporarilyAdFree)
        #expect(policy.adsAllowed)
    }

    // MARK: Interstitial gap

    @Test func firstInterstitialIsAllowed() {
        let policy = makePolicy()
        #expect(policy.canShowInterstitial(.quizStart))
        #expect(policy.canShowInterstitial(.quizFinish))
    }

    @Test func interstitialsKeepTheMinimumGap() {
        var policy = makePolicy()
        policy.recordInterstitialShown()

        clock.advance(seconds: 89)
        #expect(!policy.canShowInterstitial(.quizStart))
        #expect(!policy.canShowInterstitial(.quizFinish))

        clock.advance(seconds: 1)
        #expect(policy.canShowInterstitial(.quizStart))
        #expect(policy.canShowInterstitial(.quizFinish))
    }

    @Test func appOpenAdStartsTheGapButDoesNotCountForUpsell() {
        var policy = makePolicy()
        policy.recordAppOpenShown()
        #expect(!policy.canShowInterstitial(.quizStart))
        #expect(policy.interstitialCount == 0)

        clock.advance(seconds: 90)
        #expect(policy.canShowInterstitial(.quizStart))
    }

    // MARK: Half-time

    @Test func halftimeIsOffByDefault() {
        #expect(!makePolicy().canShowInterstitial(.halftime))
    }

    @Test func halftimeCanBeSwitchedOnAndStillKeepsTheGap() {
        var policy = makePolicy(AdConfig(halftimeInterstitialEnabled: true))
        #expect(policy.canShowInterstitial(.halftime))
        policy.recordInterstitialShown()
        #expect(!policy.canShowInterstitial(.halftime))
    }

    @Test func halftimeBreakIsAfterQuestionTen() {
        #expect(AdPolicy.isHalftimeBreak(questionIndex: 9, total: 20))
        #expect(!AdPolicy.isHalftimeBreak(questionIndex: 8, total: 20))
        #expect(!AdPolicy.isHalftimeBreak(questionIndex: 10, total: 20))
        // With exactly 10 questions that press is Finish, not half-time.
        #expect(!AdPolicy.isHalftimeBreak(questionIndex: 9, total: 10))
    }

    // MARK: Upsell

    @Test func upsellIsDueAfterEveryThirdInterstitial() {
        var policy = makePolicy()
        let due = (1...7).map { _ in policy.recordInterstitialShown() }
        #expect(due == [false, false, true, false, false, true, false])
    }

    // MARK: App open

    @Test func noAppOpenWithoutABackgroundVisit() {
        var policy = makePolicy()
        let shows2 = policy.consumeReturnFromBackground()
        #expect(!shows2)
    }

    @Test func appOpenNeedsALongEnoughAbsence() {
        var policy = makePolicy()
        policy.recordEnteredBackground()
        clock.advance(hours: 3.9)
        let shows3 = policy.consumeReturnFromBackground()
        #expect(!shows3)

        policy.recordEnteredBackground()
        clock.advance(hours: 4)
        let shows4 = policy.consumeReturnFromBackground()
        #expect(shows4)
    }

    @Test func aReturnIsOnlyCountedOnce() {
        var policy = makePolicy()
        policy.recordEnteredBackground()
        clock.advance(hours: 5)
        let shows5 = policy.consumeReturnFromBackground()
        #expect(shows5)
        let shows6 = policy.consumeReturnFromBackground()
        #expect(!shows6)
    }
}
