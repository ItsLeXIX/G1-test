//
//  G1_testApp.swift
//  G1 test
//
//  Created by Parsa Jalali on 04.08.25.
//

import SwiftUI

@main
struct G1_testApp: App {
    // Single shared store for the user's missed questions, injected into
    // the environment so any screen can read or update it.
    @State private var mistakes = MistakesStore()
    @State private var ads: AdCoordinator
    @State private var entitlements: EntitlementStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let ads = AdCoordinator(provider: PlaceholderAdProvider(), defaults: .standard)
        _ads = State(initialValue: ads)
        _entitlements = State(initialValue: EntitlementStore(
            service: StoreKitPurchaseService(), ads: ads, defaults: .standard
        ))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(mistakes)
                .environment(ads)
                .environment(entitlements)
                .task {
                    // Ownership first, so a paying user gets no launch ad.
                    // After a timeout, skip the launch ad: by then the user
                    // is already using the app.
                    if await entitlements.start() {
                        await ads.appDidLaunch()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: ads.appDidEnterBackground()
            case .active:
                Task {
                    await entitlements.refresh()
                    await ads.appDidBecomeActive()
                }
            default: break
            }
        }
    }
}
