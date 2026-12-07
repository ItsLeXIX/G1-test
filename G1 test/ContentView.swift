//
//  ContentView.swift
//  G1 test
//
//  Created by Parsa Jalali on 04.08.25.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            WelcomeView()
        }
    }
}

#Preview {
    ContentView()
        .environment(MistakesStore())
        .environment(AdCoordinator(provider: PlaceholderAdProvider()))
}
