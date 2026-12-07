//
//  QuizViewModel.swift
//  G1 test
//
//  Owns the state and logic of a single quiz session: question order,
//  shuffled answer choices, the current selection, scoring, and recording
//  mistakes. Keeping this out of the View makes the flow easy to reason
//  about and test.
//

import Foundation
import Observation

/// What kind of set is being played. Drives order, restart and navigation.
enum QuizKind: Equatable {
    /// One of the numbered tests: shuffled, Back is replaced by Exit.
    case practice
    /// The G1-style mock exam: rules then signs, fresh questions on restart.
    case mock
    /// Reviewing missed questions: shuffled, normal Back button.
    case mistakes
}

/// Pass/fail for a mock exam, using the real G1 rule: at least 80 %
/// (16 of 20) in road rules AND in road signs.
struct MockExamResult: Equatable {
    static let passFraction = 0.8

    let rulesCorrect: Int
    let rulesTotal: Int
    let signsCorrect: Int
    let signsTotal: Int

    /// Correct answers needed in a section of `total` questions.
    static func passMark(for total: Int) -> Int {
        Int((Double(total) * passFraction).rounded(.up))
    }

    var rulesPassed: Bool { rulesCorrect >= Self.passMark(for: rulesTotal) }
    var signsPassed: Bool { signsCorrect >= Self.passMark(for: signsTotal) }
    var passed: Bool { rulesPassed && signsPassed }
}

@Observable
final class QuizViewModel {

    /// A single answer option, with a stable identity for SwiftUI and a
    /// pre-computed `isCorrect` flag so the view never needs the original index.
    struct Choice: Identifiable, Equatable {
        let id = UUID()
        let text: String
        let isCorrect: Bool
    }

    let title: String
    let language: AppLanguage
    let kind: QuizKind

    private(set) var questions: [Question]
    private var choicesByQuestion: [String: [Choice]] = [:]

    private(set) var currentIndex = 0
    private(set) var selectedChoiceID: UUID?
    private(set) var isAnswered = false
    private(set) var correctCount = 0
    /// Correct answers per section, for the mock exam result.
    private(set) var correctByCategory: [QuestionCategory: Int] = [:]
    var showResults = false
    /// True once the last question has been answered and results were shown.
    /// Cleared by `restart()`, so a finished set always starts fresh.
    private(set) var isFinished = false

    private let mistakes: MistakesStore

    init(title: String, language: AppLanguage, questions: [Question],
         mistakes: MistakesStore, kind: QuizKind = .practice) {
        self.title = title
        self.language = language
        self.kind = kind
        // The mock exam keeps its rules-then-signs order.
        self.questions = kind == .mock ? questions : questions.shuffled()
        self.mistakes = mistakes
        rebuildChoices()
    }

    // MARK: - Derived state

    var isEmpty: Bool { questions.isEmpty }
    var total: Int { questions.count }

    var currentQuestion: Question? {
        questions.indices.contains(currentIndex) ? questions[currentIndex] : nil
    }

    var currentChoices: [Choice] {
        guard let q = currentQuestion else { return [] }
        return choicesByQuestion[q.id] ?? []
    }

    var isLastQuestion: Bool { currentIndex >= questions.count - 1 }

    /// Number of questions in one section of this set.
    func total(in category: QuestionCategory) -> Int {
        questions.filter { $0.category == category }.count
    }

    /// Pass/fail by section; only for the mock exam.
    var mockResult: MockExamResult? {
        guard kind == .mock else { return nil }
        return MockExamResult(
            rulesCorrect: correctByCategory[.rules, default: 0],
            rulesTotal: total(in: .rules),
            signsCorrect: correctByCategory[.signs, default: 0],
            signsTotal: total(in: .signs)
        )
    }

    var progressValue: Double {
        guard !questions.isEmpty else { return 0 }
        return Double(currentIndex + 1) / Double(questions.count)
    }

    // MARK: - Actions

    /// Records the user's answer for the current question (once).
    func select(_ choice: Choice) {
        guard !isAnswered, let q = currentQuestion else { return }
        selectedChoiceID = choice.id
        isAnswered = true
        if choice.isCorrect {
            correctCount += 1
            correctByCategory[q.category, default: 0] += 1
            mistakes.clear(q.id)        // a corrected mistake leaves the list
        } else {
            mistakes.record(q.id)
        }
    }

    /// Advances to the next question, or shows results if finished.
    func advance() {
        if isLastQuestion {
            isFinished = true
            showResults = true
        } else {
            currentIndex += 1
            selectedChoiceID = nil
            isAnswered = false
        }
    }

    /// Restarts the set. Mock exams draw a fresh set from the whole bank;
    /// other sets reshuffle the same questions.
    func restart() {
        if kind == .mock {
            questions = QuestionBank.mockTest(language: language)
        } else {
            questions.shuffle()
        }
        rebuildChoices()
        currentIndex = 0
        selectedChoiceID = nil
        isAnswered = false
        correctCount = 0
        correctByCategory = [:]
        isFinished = false
        showResults = false
    }

    // MARK: - Helpers

    private func rebuildChoices() {
        choicesByQuestion = Dictionary(
            uniqueKeysWithValues: questions.map { ($0.id, Self.makeChoices(for: $0)) }
        )
    }

    private static func makeChoices(for q: Question) -> [Choice] {
        q.options.enumerated()
            .map { Choice(text: $0.element, isCorrect: $0.offset == q.correctIndex) }
            .shuffled()
    }
}

