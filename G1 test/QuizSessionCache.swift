//
//  QuizSessionCache.swift
//  G1 test
//
//  Keeps half-finished quiz sessions while the user stays in the test menu,
//  so leaving a set with Back and reopening it resumes where they were.
//

import Foundation

final class QuizSessionCache {
    private var sessions: [String: QuizViewModel] = [:]

    /// The in-progress session for `key`, or a new one from `make`.
    func session(for key: String, make: () -> QuizViewModel) -> QuizViewModel {
        if let existing = sessions[key], existing.isInProgress {
            return existing
        }
        let session = make()
        sessions[key] = session
        return session
    }
}
