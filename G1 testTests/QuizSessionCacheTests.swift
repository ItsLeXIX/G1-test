//
//  QuizSessionCacheTests.swift
//  G1 testTests
//

import Testing
@testable import G1_test

@Suite("QuizSessionCache")
struct QuizSessionCacheTests {
    private let cache = QuizSessionCache()

    private func newSession() -> QuizViewModel {
        let (store, _) = TestData.isolatedMistakes()
        return QuizViewModel(title: "Test", language: .english,
                             questions: TestData.questions(2), mistakes: store)
    }

    private func answer(_ vm: QuizViewModel) throws {
        vm.select(try #require(vm.currentChoices.first))
    }

    @Test func anUntouchedSessionIsReplaced() {
        let first = cache.session(for: "test-1", make: newSession)
        let second = cache.session(for: "test-1", make: newSession)
        #expect(first !== second)
    }

    @Test func aStartedSessionIsResumed() throws {
        let first = cache.session(for: "test-1", make: newSession)
        try answer(first)
        let second = cache.session(for: "test-1", make: newSession)
        #expect(first === second)
    }

    @Test func aFinishedSessionIsReplaced() throws {
        let first = cache.session(for: "test-1", make: newSession)
        for _ in 0..<first.total {
            try answer(first)
            first.advance()
        }
        #expect(!first.isInProgress)
        let second = cache.session(for: "test-1", make: newSession)
        #expect(first !== second)
    }

    @Test func sessionsAreKeptPerSet() throws {
        let first = cache.session(for: "test-1", make: newSession)
        try answer(first)
        let other = cache.session(for: "test-2", make: newSession)
        #expect(first !== other)
    }
}
