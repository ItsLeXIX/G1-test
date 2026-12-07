//
//  AdBanner.swift
//  G1 test
//
//  Pins a banner under a screen. The banner gets its own space (it never
//  floats over the content) with a clear gap above it, so it can't sit on
//  or next to a button and collect accidental taps.
//

import SwiftUI

enum AdLayout {
    /// Minimum clear space between an ad and any tappable control.
    static let controlGap: CGFloat = 16
}

private struct AdBannerModifier: ViewModifier {
    let language: AppLanguage?
    @Environment(AdCoordinator.self) private var ads
    @State private var showPaywall = false

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let banner = ads.banner(language: language) {
                Button(AppStrings.both(\.removeAds, for: language)) {
                    showPaywall = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("ad.removeAds")

                banner.padding(.top, AdLayout.controlGap)
            }
        }
        // On the stack, not the button: it stays open after buying.
        .sheet(isPresented: $showPaywall) {
            PaywallView(language: language)
        }
    }
}

extension View {
    /// `language` is nil on bilingual screens.
    func adBanner(language: AppLanguage?) -> some View {
        modifier(AdBannerModifier(language: language))
    }
}
