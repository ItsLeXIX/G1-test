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
    static let adFreeKey = "adFreeUntil"

    private var policy: AdPolicy
    @ObservationIgnored private let provider: any AdProvider
    @ObservationIgnored private var hasLaunched = false
    @ObservationIgnored private var isPresenting = false

    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var expiry: Task<Void, Never>?

    /// Set after every Nth interstitial. The test menu shows the upsell.
    private(set) var isUpsellDue = false

    /// `defaults` keeps the rewarded ad-free time across launches.
    init(provider: any AdProvider, policy: AdPolicy = AdPolicy(), defaults: UserDefaults? = nil) {
        self.provider = provider
        self.policy = policy
        self.defaults = defaults
        if let saved = defaults?.object(forKey: Self.adFreeKey) as? Date {
            self.policy.restoreAdFree(until: saved)
            saveAdFree()
            scheduleAdFreeExpiry()
        }
    }

    var showsAds: Bool { policy.adsAllowed }
    var isTemporarilyAdFree: Bool { policy.isTemporarilyAdFree }
    var rewardedAdFreeMinutes: Int { policy.config.rewardedAdFreeMinutes }

    func setAwaitingEntitlements(_ isAwaiting: Bool) {
        policy.isAwaitingEntitlements = isAwaiting
    }

    /// Brings ads back once the rewarded time is used up.
    func refreshAdFree() {
        if policy.endAdFreeIfExpired() {
            saveAdFree()
        } else if policy.capAdFree() {
            saveAdFree()
            scheduleAdFreeExpiry()
        }
    }

    private func saveAdFree() {
        if let until = policy.adFreeUntil {
            defaults?.set(until, forKey: Self.adFreeKey)
        } else {
            defaults?.removeObject(forKey: Self.adFreeKey)
        }
    }

    private func scheduleAdFreeExpiry() {
        expiry?.cancel()
        guard let remaining = policy.adFreeRemaining else { return }
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.refreshAdFree()
        }
    }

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
        refreshAdFree()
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
            saveAdFree()
            scheduleAdFreeExpiry()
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
