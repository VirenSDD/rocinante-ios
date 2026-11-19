//
//  WordSimilarityTests.swift
//  rocinanteTests
//
//  Tests for the model-free fallback used when the on-device sentence
//  embedding isn't available. Inputs are already normalized (lowercase,
//  no punctuation), as `similarity(between:and:language:)` passes them.
//

import XCTest
@testable import rocinante

@MainActor
final class WordSimilarityTests: XCTestCase {

    private let threshold = RehearsalViewModel.similarityThreshold

    func test_identicalLine_isPerfectMatch() {
        let line = "no estoy en barcelona estoy aquí leches"
        XCTAssertEqual(WordMatchComparisonService.wordSimilarity(line, line), 1.0)
    }

    func test_accentsIgnored() {
        XCTAssertEqual(
            WordMatchComparisonService.wordSimilarity("qué hora es", "que hora es"),
            1.0
        )
    }

    func test_oneWrongWordInTen_passes() {
        let expected = "la ventura va guiando nuestras cosas mejor de lo que"
        let spoken   = "la ventura va guiando nuestras cosas mucho de lo que"
        let score = WordMatchComparisonService.wordSimilarity(expected, spoken)
        XCTAssertEqual(score, 0.9, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(score, threshold)
    }

    func test_missingHalfTheLine_fails() {
        let expected = "qué pasa qué hora es qué haces aquí pero tú no estabas en barcelona"
        let spoken   = "qué pasa qué hora es qué haces aquí"
        XCTAssertLessThan(WordMatchComparisonService.wordSimilarity(expected, spoken), threshold)
    }

    func test_differentLine_fails() {
        XCTAssertLessThan(
            WordMatchComparisonService.wordSimilarity("calla que le vas a despertar", "buenos días a todos"),
            threshold
        )
    }

    func test_emptyInput_isZero() {
        XCTAssertEqual(WordMatchComparisonService.wordSimilarity("", "hola"), 0)
        XCTAssertEqual(WordMatchComparisonService.wordSimilarity("hola", ""), 0)
    }
}

@MainActor
final class WordMatchNormalizationTests: XCTestCase {

    /// Script text has Spanish punctuation and capitals; the recognizer
    /// emits neither. A word-perfect delivery must score 1.0.
    func test_scriptPunctuationAndCapitals_ignored() async throws {
        let score = try await WordMatchComparisonService().similarity(
            between: "¡María! ¡María! ¿Quién es éste?",
            and: "maría maría quién es este",
            language: "es-ES"
        )
        XCTAssertEqual(score, 1.0)
    }

    /// Punctuation between words without a space must still split them.
    func test_punctuationWithoutSpace_splitsWords() {
        XCTAssertEqual(WordMatchComparisonService.words("despertar...?¡Lo"), ["despertar", "lo"])
    }
}
