// No editable SwiftUI quiz view file was provided to make the requested changes.
// Unable to locate the existing quiz view source that receives QuestionBank.mockTest(language: language).
// Therefore, no edits were made. Please provide the quiz view source file to proceed.

//
//  QuestionBank.swift
//  G1 test
//
//  Loads the question bank from the bundled questions.json and provides
//  simple, read-only queries. Questions are static data, so this is a
//  lightweight replacement for the previous Core Data store + seeder.
//

import Foundation
import UIKit

/// Checks whether an image asset is present in the app bundle.
enum ImageAvailability {
    static func exists(_ name: String) -> Bool {
        UIImage(named: name) != nil
    }
}

enum QuestionBank {
    /// All questions, loaded once and cached.
    static let all: [Question] = load()

    /// Distinct test numbers available for a language, in order.
    static func tests(for language: AppLanguage) -> [Int] {
        Set(all.filter { $0.language == language }.map(\.test)).sorted()
    }

    /// Questions for a specific language + test, in id order.
    static func questions(language: AppLanguage, test: Int) -> [Question] {
        all.filter { $0.language == language && $0.test == test }
            .sorted(by: idOrder)
    }

    /// A 40-question mock exam: 20 random road rules, then 20 random road signs.
    static func mockTest(language: AppLanguage, count: Int = 40) -> [Question] {
        let languageQuestions = all.filter { $0.language == language }
        let rules = Array(languageQuestions.filter { $0.category == .rules }.shuffled().prefix(20))
        let signs = Array(languageQuestions.filter { $0.category == .signs }.shuffled().prefix(20))
        return rules + signs
    }

    /// Questions matching a set of ids, restricted to one language.
    static func questions(ids: Set<String>, language: AppLanguage) -> [Question] {
        all.filter { $0.language == language && ids.contains($0.id) }
            .sorted(by: idOrder)
    }

    /// Orders ids like "fa-181" < "fa-200" by their number. Comparing the
    /// strings directly would put "fa-200" before "fa-181".]
    private static func idOrder(_ a: Question, _ b: Question) -> Bool {
        a.id.compare(b.id, options: .numeric) == .orderedAscending
    }

    // MARK: - Loading

    private struct QuestionFile: Codable { let questions: [Question] }

    private static func load() -> [Question] {
        guard let url = Bundle.main.url(forResource: "questions", withExtension: "json") else {
            assertionFailure("questions.json is missing from the app bundle.")
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(QuestionFile.self, from: data).questions
        } catch {
            assertionFailure("Failed to load questions.json: \(error)")
            return []
        }
    }
}
