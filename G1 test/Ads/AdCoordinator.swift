//
//  AdCoordinator.swift
//  G1 test
//
//  The only object screens talk to about ads. It asks AdPolicy first and
//  only then the provider, so a user who shouldn't see ads causes no ad
//  requests at all. Injected with .environment(...) like MistakesStore.
//

import Observation
import SwiftUI

@MainActor
@Observable
final class AdCoordinator {
    private var policy: AdPolicy
    @ObservationIgnored private let provider: any AdProvider
    @ObservationIgnored private var hasLaunched = false
    @ObservationIgnored private var isPresenting = false

    /// Set after every Nth interstitial. The upsell sheet will read this.
    private(set) var isUpsellDue = false

    init(provider: any AdProvider, policy: AdPolicy = AdPolicy()) {
        self.provider = provider
        self.policy = policy
    }

    var showsAds: Bool { policy.adsAllowed }

    func setPremium(_ isPremium: Bool) {
        policy.isPremium = isPremium
    }

    func setCanRequestAds(_ canRequestAds: Bool) {
        policy.canRequestAds = canRequestAds
    }

    func dismissUpsell() {
        isUpsellDue = false
    }

    // MARK: - Inline ads

    func banner(language: AppLanguage?) -> AnyView? {
        showsAds ? provider.banner(language: language) : nil
    }

    func nativeAd(language: AppLanguage) -> AnyView? {
        showsAds ? provider.nativeAd(language: language) : nil
    }

    // MARK: - Full-screen ads

    /// Returns when it is fine to continue, whether or not an ad was shown.
    func showInterstitialIfDue(_ moment: InterstitialMoment, language: AppLanguage) async {
        guard !isPresenting, policy.canShowInterstitial(moment) else { return }
        isPresenting = true
        defer { isPresenting = false }
        if await provider.showInterstitial(language: language) {
            if policy.recordInterstitialShown() { isUpsellDue = true }
        }
    }

    /// Cold start. Safe to call more than once.
    func appDidLaunch() async {
        guard !hasLaunched else { return }
        hasLaunched = true
        await showAppOpen()
    }

    func appDidEnterBackground() {
        policy.recordEnteredBackground()
    }

    func appDidBecomeActive() async {
        guard policy.consumeReturnFromBackground() else { return }
        await showAppOpen()
    }

    /// User-initiated: watch one ad, get some time without ads.
    func watchRewardedAd(language: AppLanguage?) async {
        guard !isPresenting, showsAds else { return }
        isPresenting = true
        defer { isPresenting = false }
        if await provider.showRewarded(language: language) {
            policy.grantRewardedAdFree()
        }
    }

    private func showAppOpen() async {
        guard !isPresenting, policy.adsAllowed else { return }
        isPresenting = true
        defer { isPresenting = false }
        if await provider.showAppOpen() {
            policy.recordAppOpenShown()
        }
    }
}
