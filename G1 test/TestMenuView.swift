//
//  TestMenuView.swift
//  G1 test
//
//  A single, language-agnostic menu that replaces the old duplicated
//  EnglishTestMenuView / PersianTestMenuView. The list of tests is driven
//  by the data in QuestionBank, so it always matches the questions that
//  actually exist — no more dead placeholder buttons.
//

import SwiftUI

struct TestMenuView: View {
    let language: AppLanguage

    @Environment(MistakesStore.self) private var mistakes
    @Environment(AdCoordinator.self) private var ads

    @State private var openQuiz: QuizRoute?
    @State private var isOpening = false
    @State private var showUpsell = false

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        let strings = AppStrings(language: language)

        ScrollView {
            LazyVGrid(columns: columns, spacing: 16) {
                // One tile per available test.
                ForEach(QuestionBank.tests(for: language), id: \.self) { test in
                    menuButton(
                        title: strings.testTitle(test),
                        kind: .practice,
                        questions: { QuestionBank.questions(language: language, test: test) },
                        color: .teal
                    )
                }

                // Mock exam: 20 road rules, then 20 road signs, like the real G1.
                menuButton(
                    title: strings.mockTest,
                    kind: .mock,
                    questions: { QuestionBank.mockTest(language: language) },
                    color: .indigo
                )

                // Mistakes review.
                let missed = QuestionBank.questions(ids: mistakes.missedIDs, language: language)
                menuButton(
                    title: strings.mistakes,
                    badge: badged(strings.mistakes, count: missed.count, strings: strings),
                    kind: .mistakes,
                    questions: { missed },
                    color: .orange
                )
            }
            .padding()
        }
        .adBanner(language: language)
        // Offered on returning to the menu, never on top of a question.
        .onAppear {
            if ads.isUpsellDue && ads.showsAds { showUpsell = true }
        }
        .sheet(isPresented: $showUpsell, onDismiss: { ads.dismissUpsell() }) {
            PaywallView(language: language, isUpsell: true)
        }
        .navigationTitle(strings.selectTest)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openQuiz) { route in
            QuizView(viewModel: route.viewModel)
                .id(route.id)
        }
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    // MARK: - Helpers

    private func menuButton(
        title: String,
        badge: String? = nil,
        kind: QuizKind,
        questions: @escaping () -> [Question],
        color: Color
    ) -> some View {
        Button {
            startQuiz(title: title, kind: kind, questions: questions)
        } label: {
            MenuTile(title: badge ?? title, color: color)
        }
    }

    /// Shows the interstitial (if one is due) first, then opens a fresh quiz.
    /// Every start is a new session: leaving a test discards its progress.
    private func startQuiz(title: String, kind: QuizKind, questions: () -> [Question]) {
        guard !isOpening else { return }
        let viewModel = QuizViewModel(title: title, language: language,
                                      questions: questions(), mistakes: mistakes, kind: kind)
        isOpening = true
        Task {
            // No ad in front of an empty "no mistakes yet" screen.
            if !viewModel.isEmpty {
                await ads.showInterstitialIfDue(.quizStart, language: language)
            }
            openQuiz = QuizRoute(viewModel: viewModel)
            isOpening = false
        }
    }

    private func badged(_ title: String, count: Int, strings: AppStrings) -> String {
        count > 0 ? "\(title) (\(strings.localizedNumber(count)))" : title
    }
}

/// A quiz being shown on top of the menu.
private struct QuizRoute: Identifiable, Hashable {
    let id = UUID()
    let viewModel: QuizViewModel

    static func == (a: QuizRoute, b: QuizRoute) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A single grid button used in the test menu.
private struct MenuTile: View {
    let title: String
    var color: Color = .teal

    var body: some View {
        Text(title)
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity, minHeight: 28)
            .padding()
            .background(color, in: .rect(cornerRadius: 12))
            .foregroundStyle(.white)
    }
}

#Preview("English") {
    NavigationStack { TestMenuView(language: .english) }
        .environment(MistakesStore())
        .previewStores()
}

#Preview("Persian") {
    NavigationStack { TestMenuView(language: .persian) }
        .environment(MistakesStore())
        .previewStores()
}
