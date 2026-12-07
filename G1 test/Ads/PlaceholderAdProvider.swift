//
//  PlaceholderAdProvider.swift
//  G1 test
//
//  Labelled grey stand-ins at real ad sizes, used until AdMob is added.
//  Full-screen placeholders are presented from the top view controller
//  (as ad SDKs do), so they also work while a sheet is open.
//

import SwiftUI
import UIKit

@MainActor
final class PlaceholderAdProvider: AdProvider {

    func banner(language: AppLanguage?) -> AnyView {
        // Anchored adaptive banners are about 50pt on phones, 90pt on iPads.
        let height: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 90 : 50
        return AnyView(
            Text(AppStrings.adLabel(for: language))
                .font(.caption)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(Color.gray.opacity(0.25))
                .accessibilityIdentifier("ad.banner")
        )
    }

    func nativeAd(language: AppLanguage) -> AnyView {
        AnyView(
            Text(AppStrings(language: language).adLabel)
                .font(.caption.bold())
                .padding(8)
                .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                .background(Color.gray.opacity(0.25), in: .rect(cornerRadius: 12))
                .accessibilityIdentifier("ad.native")
        )
    }

    func showInterstitial(language: AppLanguage?) async -> Bool {
        await present(language: language, isRewarded: false) != nil
    }

    func showAppOpen() async -> Bool {
        await present(language: nil, isRewarded: false) != nil
    }

    func showRewarded(language: AppLanguage?) async -> Bool {
        await present(language: language, isRewarded: true) == true
    }

    /// nil if nothing could be shown; otherwise whether a reward was earned.
    private func present(language: AppLanguage?, isRewarded: Bool) async -> Bool? {
        guard let presenter = topViewController() else { return nil }
        return await withCheckedContinuation { continuation in
            let host = UIHostingController(rootView: AnyView(EmptyView()))
            // Keeps the screen underneath "appeared", so its state isn't reset.
            host.modalPresentationStyle = .overFullScreen
            var isClosed = false
            host.rootView = AnyView(
                FullScreenPlaceholder(language: language, isRewarded: isRewarded) { [weak host] earned in
                    guard !isClosed else { return }
                    isClosed = true
                    guard let host else { return continuation.resume(returning: earned) }
                    host.dismiss(animated: true) { continuation.resume(returning: earned) }
                }
            )
            presenter.present(host, animated: true)
        }
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed {
            top = next
        }
        // Still presenting something that is on its way out: skip this ad.
        return top?.presentedViewController == nil ? top : nil
    }
}

private struct FullScreenPlaceholder: View {
    let language: AppLanguage?
    let isRewarded: Bool
    /// The argument is whether the reward was earned.
    let onClose: (Bool) -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text(AppStrings.adLabel(for: language))
                .font(.title)

            if isRewarded {
                Button(AppStrings.both(\.claimReward, for: language)) { onClose(true) }
                    .buttonStyle(.borderedProminent)
            }

            Button(AppStrings.both(\.closeAd, for: language)) { onClose(false) }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("ad.close")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGray4))
        .environment(\.layoutDirection,
                     language?.isRightToLeft == true ? .rightToLeft : .leftToRight)
    }
}
