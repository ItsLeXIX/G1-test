//
//  EntitlementStore.swift
//  G1 test
//
//  Whether the user owns "Remove Ads". The answer always comes from the
//  store; a cached copy only avoids a flash of ads at launch and is checked
//  again straight away. Buying and restoring never need an account.
//

import Foundation
import Observation

@MainActor
@Observable
final class EntitlementStore {
    enum PurchaseResult: Equatable {
        case purchased, cancelled, pending, failed
    }

    enum RestoreResult: Equatable {
        case restored, nothingToRestore, cancelled, failed
    }

    static let cacheKey = "cachedPremium"

    private(set) var isPremium: Bool
    /// nil until loaded (or if the store can't be reached).
    private(set) var price: String?

    @ObservationIgnored private let service: any PurchaseService
    @ObservationIgnored private let ads: AdCoordinator
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var listener: Task<Void, Never>?
    /// Numbers each check, so a slow old answer can't replace a newer one.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var appliedGeneration = 0

    init(service: any PurchaseService, ads: AdCoordinator, defaults: UserDefaults?) {
        self.service = service
        self.ads = ads
        self.defaults = defaults
        let cached = defaults?.bool(forKey: Self.cacheKey) ?? false
        isPremium = cached
        ads.setPremium(cached)
        // Don't request any ad before knowing whether this user paid.
        ads.setAwaitingEntitlements(!cached)
    }

    var isTemporarilyAdFree: Bool { ads.isTemporarilyAdFree }
    var showsAds: Bool { ads.showsAds }

    /// Call at launch: starts listening for changes and checks ownership.
    /// If the store hasn't answered within `timeout`, the user is treated as
    /// free for now; a late "paid" answer still removes the ads.
    /// Returns false when it timed out.
    @discardableResult
    func start(timeout: Duration = .seconds(3)) async -> Bool {
        if listener == nil {
            let changes = service.entitlementChanges()
            listener = Task { [weak self] in
                for await _ in changes {
                    await self?.refresh()
                }
            }
        }
        let (race, finish) = AsyncStream.makeStream(of: Bool.self)
        Task {
            await refresh()
            finish.yield(true)
        }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            finish.yield(false)
        }
        var answered = false
        for await first in race {
            answered = first
            break
        }
        timer.cancel()
        if !answered { ads.setAwaitingEntitlements(false) }
        return answered
    }

    func refresh() async {
        generation += 1
        let mine = generation
        let owned = await service.hasPremiumEntitlement()
        guard mine > appliedGeneration else { return }
        appliedGeneration = mine
        apply(owned)
    }

    func loadPrice() async {
        guard price == nil else { return }
        price = try? await service.price()
    }

    func purchase() async -> PurchaseResult {
        do {
            switch try await service.purchase() {
            case .purchased:
                generation += 1
                appliedGeneration = generation
                apply(true)
                return .purchased
            case .pending:
                return .pending
            case .cancelled:
                return .cancelled
            }
        } catch {
            return .failed
        }
    }

    func restore() async -> RestoreResult {
        var failure: RestoreResult?
        do {
            try await service.restore()
        } catch PurchaseError.cancelled {
            failure = .cancelled
        } catch {
            failure = .failed
        }
        // The purchase may already be on this device even if syncing failed.
        await refresh()
        if isPremium { return .restored }
        return failure ?? .nothingToRestore
    }

    private func apply(_ owned: Bool) {
        isPremium = owned
        defaults?.set(owned, forKey: Self.cacheKey)
        ads.setPremium(owned)
        ads.setAwaitingEntitlements(false)
    }
}
