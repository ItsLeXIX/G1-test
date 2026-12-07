//
//  QuizView.swift
//  G1 test
//
//  Renders a quiz session driven by QuizViewModel. The view only displays
//  state and forwards user taps.
//

import SwiftUI

struct QuizView: View {
    @State private var vm: QuizViewModel
    private let strings: AppStrings
    @Environment(\.dismiss) private var dismiss
    @Environment(AdCoordinator.self) private var ads
    @State private var isAdvancing = false
    @State private var showExitConfirmation = false

    /// Numbered tests and the mock exam replace Back with an Exit button
    /// that asks first, because leaving discards progress. Mistakes review
    /// keeps the normal Back button.
    private var usesExitButton: Bool { vm.kind != .mistakes }

    init(viewModel: QuizViewModel) {
        _vm = State(initialValue: viewModel)
        self.strings = AppStrings(language: viewModel.language)
    }

    var body: some View {
        Group {
            if vm.isEmpty {
                emptyState
            } else {
                quiz
            }
        }
        .adBanner(language: vm.language)
        .navigationTitle(vm.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(usesExitButton)
        .toolbar {
            if usesExitButton && !vm.isFinished {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showExitConfirmation = true
                    } label: {
                        Label(strings.exit, systemImage: "xmark")
                    }
                }
            }
        }
        .confirmationDialog(strings.leaveTestTitle,
                            isPresented: $showExitConfirmation,
                            titleVisibility: .visible) {
            Button(strings.exitAndDiscard, role: .destructive) { dismiss() }
            Button(strings.continueTest, role: .cancel) {}
        } message: {
            Text(strings.leaveTestMessage)
        }
        .environment(\.layoutDirection, vm.language.isRightToLeft ? .rightToLeft : .leftToRight)
        .onAppear {
            // Safety net: never reopen a set that was already finished.
            if vm.isFinished { vm.restart() }
        }
        .sheet(isPresented: $vm.showResults, onDismiss: closeIfFinished) {
            ResultsView(
                score: vm.correctCount,
                total: vm.total,
                mockResult: vm.mockResult,
                strings: strings,
                onRetry: { vm.restart() }
            )
            // The native ad and the mock exam's section scores need more room.
            .presentationDetents(ads.showsAds || vm.kind == .mock ? [.large] : [.medium])
        }
    }

    /// Runs whenever the results sheet goes away. "Try again" restarts the
    /// set (isFinished is cleared), so we stay. "Done" or swiping the sheet
    /// down leaves a finished set: reset it and return to the test list.
    private func closeIfFinished() {
        guard vm.isFinished else { return }
        vm.restart()
        dismiss()
    }

    /// Next / Finish. Interstitials only run here, after the current
    /// question has been answered and before anything new appears.
    private func advance() {
        guard !isAdvancing else { return }
        let moment: InterstitialMoment
        if vm.isLastQuestion {
            moment = .quizFinish
        } else if AdPolicy.isHalftimeBreak(questionIndex: vm.currentIndex, total: vm.total) {
            moment = .halftime
        } else {
            vm.advance()
            return
        }

        isAdvancing = true
        Task {
            await ads.showInterstitialIfDue(moment, language: vm.language)
            vm.advance()
            isAdvancing = false
        }
    }

    // MARK: - Quiz content

    private var quiz: some View {
        VStack(spacing: 16) {
            ProgressView(value: vm.progressValue)
            Text(strings.progress(vm.currentIndex + 1, vm.total))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let question = vm.currentQuestion {
                ScrollView {
                    VStack(spacing: 16) {
                        Text(question.text)
                            .font(.headline)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if question.hasImage, let name = question.imageName {
                            Image(name)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 220)
                        }

                        VStack(spacing: 10) {
                            ForEach(vm.currentChoices) { choice in
                                ChoiceButton(
                                    text: choice.text,
                                    isSelected: vm.selectedChoiceID == choice.id,
                                    isCorrect: choice.isCorrect,
                                    showAnswer: vm.isAnswered
                                ) {
                                    vm.select(choice)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Button(action: advance) {
                Text(vm.isLastQuestion ? strings.finish : strings.next)
                    .bold()
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(vm.isAnswered ? Color.blue : Color.gray,
                                in: .rect(cornerRadius: 10))
                    .foregroundStyle(.white)
            }
            .disabled(!vm.isAnswered)
        }
        .padding()
    }

    // MARK: - Empty state

    private var emptyState: some View {
        ContentUnavailableView(
            strings.mistakes,
            systemImage: "checkmark.seal",
            description: Text(strings.noMistakes)
        )
    }
}

// MARK: - Choice button

private struct ChoiceButton: View {
    let text: String
    let isSelected: Bool
    let isCorrect: Bool
    let showAnswer: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: iconName)
                Text(text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(background, in: .rect(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10).stroke(borderColor, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(showAnswer && !isSelected) // lock other options after reveal
    }

    private var iconName: String {
        if showAnswer {
            return isCorrect ? "checkmark.circle.fill"
                 : (isSelected ? "xmark.circle.fill" : "circle")
        }
        return isSelected ? "largecircle.fill.circle" : "circle"
    }

    private var background: Color {
        if showAnswer {
            if isCorrect { return .green.opacity(0.30) }
            if isSelected { return .red.opacity(0.30) }
            return .gray.opacity(0.12)
        }
        return isSelected ? .gray.opacity(0.18) : .gray.opacity(0.12)
    }

    private var borderColor: Color {
        if showAnswer {
            if isCorrect { return .green }
            if isSelected { return .red }
        }
        return .gray.opacity(0.3)
    }
}

// MARK: - Results

private struct ResultsView: View {
    let score: Int
    let total: Int
    /// Set for the mock exam: pass/fail by section, like the real G1.
    let mockResult: MockExamResult?
    let strings: AppStrings
    var onRetry: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AdCoordinator.self) private var ads

    var body: some View {
        ScrollView {
            VStack(spacing: AdLayout.controlGap) {
                summary

                if let ad = ads.nativeAd(language: strings.language) {
                    // Well clear of Try Again / Done.
                    ad.padding(.top, AdLayout.controlGap)
                }
            }
            .padding()
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var summary: some View {
        VStack(spacing: 16) {
            Text(strings.results).font(.title.bold())

            Text("\(strings.localizedNumber(score)) / \(strings.localizedNumber(total))")
                .font(.system(size: 44, weight: .bold, design: .rounded))

            if let mockResult {
                mockVerdict(mockResult)
            } else {
                Text(strings.feedback(score: score, total: total))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Button(strings.tryAgain) { onRetry() }
                .buttonStyle(.borderedProminent)

            Button(strings.done) { dismiss() }
                .buttonStyle(.bordered)
        }
    }

    private func mockVerdict(_ result: MockExamResult) -> some View {
        VStack(spacing: 8) {
            Text(result.passed ? strings.mockPassed : strings.mockFailed)
                .font(.headline)
                .foregroundStyle(result.passed ? .green : .red)
                .multilineTextAlignment(.center)

            sectionLine(strings.roadRules, correct: result.rulesCorrect,
                        total: result.rulesTotal, passed: result.rulesPassed)
            sectionLine(strings.roadSigns, correct: result.signsCorrect,
                        total: result.signsTotal, passed: result.signsPassed)
        }
        .padding(.horizontal)
    }

    private func sectionLine(_ name: String, correct: Int, total: Int, passed: Bool) -> some View {
        Label(strings.sectionScore(name, correct: correct, total: total,
                                   needed: MockExamResult.passMark(for: total)),
              systemImage: passed ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline)
            .foregroundStyle(passed ? .green : .red)
    }
}

#Preview {
    NavigationStack {
        QuizView(viewModel: QuizViewModel(
            title: "Test 1",
            language: .english,
            questions: QuestionBank.questions(language: .english, test: 1),
            mistakes: MistakesStore()
        ))
    }
    .environment(AdCoordinator(provider: PlaceholderAdProvider()))
}
