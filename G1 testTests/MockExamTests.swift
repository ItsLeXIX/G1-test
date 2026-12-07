//
//  MockExamTests.swift
//  G1 testTests
//
//  The mock exam: real-G1 pass rule (16/20 in BOTH sections), section
//  scoring in the view model, kept order, and a fresh draw on restart.
//

import Foundation
import Testing
@testable import G1_test

@Suite("Mock exam")
struct MockExamTests {

    // MARK: Pass rule

    @Test(arguments: [(20, 16), (10, 8), (5, 4), (1, 1), (0, 0)])
    func passMarkIsEightyPercentRoundedUp(total: Int, needed: Int) {
        #expect(MockExamResult.passMark(for: total) == needed)
    }

    @Test(arguments: [
        (16, 16, true),    // exactly the minimum in both
        (20, 20, true),
        (15, 20, false),   // rules section failed
        (20, 15, false),   // signs section failed
        (15, 15, false),
    ])
    func passesOnlyWithSixteenInBothSections(rules: Int, signs: Int, passed: Bool) {
        let result = MockExamResult(rulesCorrect: rules, rulesTotal: 20,
                                    signsCorrect: signs, signsTotal: 20)
        #expect(result.passed == passed)
    }

    @Test func totalWrongAloneDoesNotDecide() {
        // 6 wrong in total, but all 6 in one section: still a fail.
        let result = MockExamResult(rulesCorrect: 14, rulesTotal: 20,
                                    signsCorrect: 20, signsTotal: 20)
        #expect(!result.rulesPassed)
        #expect(result.signsPassed)
        #expect(!result.passed)
    }

    // MARK: View model

    private func mockVM() -> QuizViewModel {
        let (store, _) = TestData.isolatedMistakes()
        return QuizViewModel(title: "Mock", language: .english,
                             questions: QuestionBank.mockTest(language: .english),
                             mistakes: store, kind: .mock)
    }

    private func answer(_ vm: QuizViewModel, correctly: Bool) throws {
        let choice = vm.currentChoices.first(where: { $0.isCorrect == correctly })
        vm.select(try #require(choice))
        vm.advance()
    }

    @Test func mockKeepsRulesThenSignsOrder() {
        let vm = mockVM()
        let firstHalf = vm.questions.prefix(20).allSatisfy { $0.category == .rules }
        let secondHalf = vm.questions.suffix(20).allSatisfy { $0.category == .signs }
        #expect(firstHalf)
        #expect(secondHalf)
        #expect(vm.total(in: .rules) == 20)
        #expect(vm.total(in: .signs) == 20)
    }

    @Test func practiceSetsHaveNoMockResult() {
        let (store, _) = TestData.isolatedMistakes()
        let vm = QuizViewModel(title: "T", language: .english,
                               questions: TestData.questions(3), mistakes: store)
        #expect(vm.kind == .practice)
        #expect(vm.mockResult == nil)
    }

    @Test func sectionScoresAreCountedSeparately() throws {
        let vm = mockVM()
        // Rules: 15 right, 5 wrong. Signs: all 20 right.
        for i in 0..<40 {
            try answer(vm, correctly: !(i < 20 && i >= 15))
        }
        let result = try #require(vm.mockResult)
        #expect(result.rulesCorrect == 15)
        #expect(result.signsCorrect == 20)
        #expect(vm.correctCount == 35)
        #expect(!result.passed)
    }

    @Test func passingRun() throws {
        let vm = mockVM()
        for i in 0..<40 {
            // 4 wrong in each section: the most you can miss and still pass.
            let wrong = (16..<20).contains(i) || (36..<40).contains(i)
            try answer(vm, correctly: !wrong)
        }
        let result = try #require(vm.mockResult)
        #expect(result.rulesCorrect == 16)
        #expect(result.signsCorrect == 16)
        #expect(result.passed)
    }

    @Test func restartDrawsFreshQuestionsAndClearsSectionScores() throws {
        let vm = mockVM()
        let firstDraw = vm.questions.map(\.id)
        for _ in 0..<40 { try answer(vm, correctly: true) }

        vm.restart()
        #expect(vm.questions.map(\.id) != firstDraw)
        #expect(vm.questions.count == 40)
        #expect(vm.correctByCategory.isEmpty)
        let result = try #require(vm.mockResult)
        #expect(result.rulesCorrect == 0)
        #expect(result.signsCorrect == 0)
    }

    @Test func practiceRestartKeepsTheSameQuestions() throws {
        let (store, _) = TestData.isolatedMistakes()
        let input = TestData.questions(5)
        let vm = QuizViewModel(title: "T", language: .english, questions: input, mistakes: store)
        vm.restart()
        #expect(Set(vm.questions.map(\.id)) == Set(input.map(\.id)))
    }

    @Test func kindIsStored() {
        let (store, _) = TestData.isolatedMistakes()
        let vm = QuizViewModel(title: "M", language: .persian,
                               questions: [], mistakes: store, kind: .mistakes)
        #expect(vm.kind == .mistakes)
    }
}
