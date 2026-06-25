//
//  MockSemanticComparisonService.swift
//  rocinanteTests
//
//  In-memory test double for `SemanticComparisonService`.
//

import Foundation
@testable import rocinante

final class MockSemanticComparisonService: SemanticComparisonService, @unchecked Sendable {

    // MARK: - Configuration

    /// Similarity value returned by `similarity(...)`. Tests tweak this to
    /// simulate "match" (>= 0.80) or "mismatch" (< 0.80).
    var similarityToReturn: Double = 0.0
    /// Error thrown instead of returning a similarity, or `nil` to succeed.
    var errorToThrow: Error?

    // MARK: - Recorded calls

    private(set) var callCount = 0
    private(set) var receivedExpected: [String] = []
    private(set) var receivedSpoken: [String] = []
    private(set) var receivedLanguages: [String] = []

    // MARK: - SemanticComparisonService

    func similarity(between expected: String, and spoken: String, language: String) async throws -> Double {
        callCount += 1
        receivedExpected.append(expected)
        receivedSpoken.append(spoken)
        receivedLanguages.append(language)
        if let errorToThrow { throw errorToThrow }
        return similarityToReturn
    }
}
