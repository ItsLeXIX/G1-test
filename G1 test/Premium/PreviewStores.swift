//
//  PreviewStores.swift
//  G1 test
//
//  The ad and purchase objects that Xcode previews need.
//

import SwiftUI

extension View {
    @MainActor
    func previewStores() -> some View {
        let ads = AdCoordinator(provider: PlaceholderAdProvider())
        let entitlements = EntitlementStore(service: FakePurchaseService(), ads: ads, defaults: nil)
        // Previews never run the launch check, so show ads right away.
        ads.setAwaitingEntitlements(false)
        return environment(ads).environment(entitlements)
    }
}
