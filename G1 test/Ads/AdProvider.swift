//
//  AdProvider.swift
//  G1 test
//
//  What an ad network must offer. PlaceholderAdProvider implements it now;
//  an AdMob implementation can replace it without touching any screen.
//  Providers don't decide *when* to show ads: that is AdPolicy's job.
//

import SwiftUI

@MainActor
protocol AdProvider {
    /// `language` is nil on bilingual screens.
    func banner(language: AppLanguage?) -> AnyView
    func nativeAd(language: AppLanguage) -> AnyView

    /// Full-screen ads return once dismissed; false if nothing was shown.
    func showInterstitial(language: AppLanguage?) async -> Bool
    func showAppOpen() async -> Bool
    /// True only if the user earned the reward.
    func showRewarded(language: AppLanguage?) async -> Bool
}
