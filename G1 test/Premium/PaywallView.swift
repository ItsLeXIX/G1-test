//
//  PaywallView.swift
//  G1 test
//
//  The "Remove Ads" sheet: buy once, watch an ad for an ad-free hour, or
//  restore an earlier purchase. Also used as the occasional upsell.
//

import SwiftUI

struct PaywallView: View {
    /// nil on bilingual screens.
    let language: AppLanguage?
    var isUpsell = false

    @Environment(EntitlementStore.self) private var entitlements
    @Environment(AdCoordinator.self) private var ads
    @Environment(\.dismiss) private var dismiss

    @State private var isBusy = false
    @State private var status: Status?

    private enum Status {
        case pending, failed, nothingToRestore
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: entitlements.isPremium ? "checkmark.seal.fill" : "nosign")
                    .font(.system(size: 44))
                    .foregroundStyle(.teal)
                    .accessibilityHidden(true)

                if entitlements.isPremium {
                    Text(text { $0.purchaseThanks })
                        .font(.title2.bold())
                } else {
                    offer
                }

                if let status {
                    Text(text { message(status, $0) })
                        .foregroundStyle(.secondary)
                }

                Button(text { $0.close }) { dismiss() }
                    .padding(.top, 8)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.layoutDirection,
                     language?.isRightToLeft == true ? .rightToLeft : .leftToRight)
        .task { await entitlements.loadPrice() }
    }

    @ViewBuilder
    private var offer: some View {
        Text(text { isUpsell ? $0.tiredOfAds : $0.removeAdsLifetime })
            .font(.title2.bold())

        Text(text { $0.removeAdsPitch(price: entitlements.price) })
            .foregroundStyle(.secondary)

        Button {
            buy()
        } label: {
            Text(text { $0.removeAdsLifetime })
                .bold()
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isBusy)
        .accessibilityIdentifier("paywall.buy")

        if entitlements.isTemporarilyAdFree {
            Text(text { $0.adsOffForNow })
                .foregroundStyle(.secondary)
        } else if ads.showsAds {
            Button(text { $0.watchAdForAdFree(minutes: ads.rewardedAdFreeMinutes) }) {
                watchAd()
            }
            .buttonStyle(.bordered)
            .disabled(isBusy)
            .accessibilityIdentifier("paywall.rewarded")
        }

        Button(text { $0.restorePurchases }) { restore() }
            .disabled(isBusy)
            .accessibilityIdentifier("paywall.restore")
    }

    // MARK: - Actions

    private func buy() {
        run {
            switch await entitlements.purchase() {
            case .pending: status = .pending
            case .failed: status = .failed
            case .purchased, .cancelled: break
            }
        }
    }

    private func restore() {
        run {
            switch await entitlements.restore() {
            case .nothingToRestore: status = .nothingToRestore
            case .failed: status = .failed
            case .restored, .cancelled: break
            }
        }
    }

    private func watchAd() {
        run { await ads.watchRewardedAd(language: language) }
    }

    private func run(_ action: @escaping @MainActor () async -> Void) {
        guard !isBusy else { return }
        isBusy = true
        status = nil
        Task {
            await action()
            isBusy = false
        }
    }

    // MARK: - Text

    private func text(_ make: (AppStrings) -> String) -> String {
        AppStrings.both(for: language, separator: "\n", make)
    }

    private func message(_ status: Status, _ strings: AppStrings) -> String {
        switch status {
        case .pending: return strings.purchasePending
        case .failed: return strings.purchaseFailed
        case .nothingToRestore: return strings.nothingToRestore
        }
    }
}

#Preview("Persian") {
    PaywallView(language: .persian)
        .previewStores()
}
