//
//  AdPolicy.swift
//  G1 test
//
//  The rules for when an ad may be requested. Pure logic with an injected
//  clock and no SDK imports, so every rule can be unit-tested.
//

import Foundation

/// The natural breaks at which an interstitial may appear.
enum InterstitialMoment {
    case quizStart
    case quizFinish
    case halftime
}

struct AdPolicy {
    /// The question after which the optional half-time interstitial runs.
    static let halftimeQuestionNumber = 10

    let config: AdConfig
    private let now: () -> Date

    /// Bought "Remove Ads".
    var isPremium = false
    /// False until the consent flow allows ad requests.
    var canRequestAds = true

    private(set) var adFreeUntil: Date?
    private(set) var interstitialCount = 0
    private var lastFullScreenAdAt: Date?
    private var backgroundedAt: Date?

    init(config: AdConfig = AdConfig(), now: @escaping () -> Date = Date.init) {
        self.config = config
        self.now = now
    }

    // MARK: - Eligibility

    /// Earned by watching a rewarded ad.
    var isTemporarilyAdFree: Bool {
        guard let adFreeUntil else { return false }
        return now() < adFreeUntil
    }

    /// When false, no ad of any kind may be requested.
    var adsAllowed: Bool {
        canRequestAds && !isPremium && !isTemporarilyAdFree
    }

    // MARK: - Interstitials

    func canShowInterstitial(_ moment: InterstitialMoment) -> Bool {
        guard adsAllowed else { return false }
        if moment == .halftime && !config.halftimeInterstitialEnabled { return false }
        guard let last = lastFullScreenAdAt else { return true }
        return now().timeIntervalSince(last) >= TimeInterval(config.interstitialMinGapSeconds)
    }

    /// Returns true when the "Remove ads" upsell is due.
    @discardableResult
    mutating func recordInterstitialShown() -> Bool {
        lastFullScreenAdAt = now()
        interstitialCount += 1
        return interstitialCount % config.upsellEveryNInterstitials == 0
    }

    /// True when pressing Next on this question is the half-time break. Sets
    /// of 10 questions or fewer have no half-time: that press is the finish.
    static func isHalftimeBreak(questionIndex: Int, total: Int) -> Bool {
        questionIndex == halftimeQuestionNumber - 1 && total > halftimeQuestionNumber
    }

    // MARK: - App open

    mutating func recordEnteredBackground() {
        backgroundedAt = now()
    }

    /// Call once per return to the foreground. True when the user was away
    /// long enough for an App Open ad.
    mutating func consumeReturnFromBackground() -> Bool {
        guard let since = backgroundedAt else { return false }
        backgroundedAt = nil
        let away = now().timeIntervalSince(since)
        return adsAllowed && away >= TimeInterval(config.appOpenMinGapHours * 3600)
    }

    /// An App Open ad also starts the interstitial gap, so the user never
    /// gets two full-screen ads back to back. It doesn't count for the upsell.
    mutating func recordAppOpenShown() {
        lastFullScreenAdAt = now()
    }

    // MARK: - Rewarded

    mutating func grantRewardedAdFree() {
        adFreeUntil = now().addingTimeInterval(TimeInterval(config.rewardedAdFreeMinutes * 60))
    }
}
