//
//  AdConfig.swift
//  G1 test
//
//  Every numeric ad setting, with built-in defaults. Values are clamped on
//  creation so that a bad override (Remote Config, later) can't spam users.
//

import Foundation

struct AdConfig: Equatable {
    static let interstitialMinGapRange = 60...3600       // seconds
    static let appOpenMinGapRange = 1...72               // hours
    static let upsellEveryRange = 2...20                 // interstitials
    static let rewardedAdFreeRange = 15...240            // minutes

    let interstitialMinGapSeconds: Int
    let appOpenMinGapHours: Int
    let upsellEveryNInterstitials: Int
    let halftimeInterstitialEnabled: Bool
    let rewardedAdFreeMinutes: Int

    init(
        interstitialMinGapSeconds: Int = 90,
        appOpenMinGapHours: Int = 4,
        upsellEveryNInterstitials: Int = 3,
        halftimeInterstitialEnabled: Bool = false,
        rewardedAdFreeMinutes: Int = 60
    ) {
        self.interstitialMinGapSeconds = interstitialMinGapSeconds.clamped(to: Self.interstitialMinGapRange)
        self.appOpenMinGapHours = appOpenMinGapHours.clamped(to: Self.appOpenMinGapRange)
        self.upsellEveryNInterstitials = upsellEveryNInterstitials.clamped(to: Self.upsellEveryRange)
        self.halftimeInterstitialEnabled = halftimeInterstitialEnabled
        self.rewardedAdFreeMinutes = rewardedAdFreeMinutes.clamped(to: Self.rewardedAdFreeRange)
    }
}

private extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
