//
//  WelcomeView.swift
//  G1 test
//
//  Created by Parsa Jalali on 04.08.25.
//

import SwiftUI

/// Landing screen: shows the app title and lets the user pick a language.
struct WelcomeView: View {
    @State private var showPaywall = false

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 24) {
                    Text("G1 Practice Test")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)

                    Text("آزمون تمرینی جی-۱")
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    Image("welcomeImage")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 240)
                        .accessibilityHidden(true)

                    VStack(spacing: 16) {
                        ForEach(AppLanguage.allCases) { language in
                            NavigationLink {
                                TestMenuView(language: language)
                            } label: {
                                Text(language.displayName)
                                    .fontWeight(.semibold)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.teal, in: .rect(cornerRadius: 12))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(.horizontal, 40)
                }
                .padding()
                .frame(maxWidth: .infinity, minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .adBanner(language: nil)
        .sheet(isPresented: $showPaywall) {
            PaywallView(language: nil)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showPaywall = true
                } label: {
                    Image(systemName: "nosign")
                }
                .accessibilityLabel(AppStrings.both(\.removeAds, for: nil))
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    AcknowledgementsView()
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("Acknowledgements")
            }
        }
    }
}

#Preview {
    NavigationStack { WelcomeView() }
        .environment(MistakesStore())
        .previewStores()
}
